# Guide DevOps MarketSense

## Architecture et outils

Le dépôt utilise GitHub et GitHub Actions, Docker/ACR, Terraform, Ansible, AKS, Prometheus, Grafana, Loki et Grafana Alloy.

- `develop` construit et publie les images puis déploie staging.
- `main` construit et publie les images puis demande l'approbation de l'environnement GitHub `production` avant le déploiement.
- Terraform crée un groupe de ressources, un réseau, un registre ACR partagé et un cluster AKS par environnement. Le module `infra/terraform/modules/platform` est réutilisable par environnement.
- Ansible installe ingress-nginx, Prometheus/Grafana et Loki/Alloy, puis déploie l'application Helm.
- PostgreSQL utilise un volume persistant Kubernetes. Chaque environnement utilise un espace de noms et un état Terraform distincts.

## Prérequis à installer localement

1. Docker Desktop.
2. Azure CLI, Terraform, `kubectl` et Helm dans PowerShell. WSL/Ubuntu n'est pas nécessaire.
3. Un abonnement Azure avec quota AKS dans la région choisie.
4. Les droits Azure nécessaires pour créer les ressources, attribuer le rôle `AcrPull` et utiliser AKS.

Dans PowerShell, tu peux installer les outils avec WinGet :

```powershell
winget install --exact --id Microsoft.AzureCLI
winget install --exact --id Hashicorp.Terraform
winget install --exact --id Kubernetes.kubectl
winget install --exact --id Helm.Helm
```

Ferme puis rouvre PowerShell, et vérifie `az version`, `terraform version`, `kubectl version --client` et `helm version --short`. Si WinGet n'est pas disponible, utilise l'installateur MSI Azure CLI et les procédures Windows officielles pour les autres outils.

Ansible n'a pas besoin d'être installé sur ton PC pour le parcours prévu : le workflow GitHub Actions l'installe sur son runner Linux et lance le déploiement. La collection `kubernetes.core` est épinglée à la version 6.6.0 pour prendre en charge le Helm 4 du projet. Lancer manuellement le playbook depuis Windows demanderait WSL ou un conteneur Linux.

La création d'AKS, d'ACR, du répartiteur de charge public et des disques persistants peut entraîner des frais. Vérifier le prix dans la région et le quota de VM avant `terraform apply`. Pour arrêter les coûts après la démonstration, exécuter `terraform destroy` dans chaque espace de travail après avoir sauvegardé les données voulues.

## Premier démarrage local

À la racine du dépôt :

```powershell
docker compose up -d --build
docker compose ps
```

L'application est accessible sur `http://localhost:5173`. Les variables API optionnelles sont documentées dans `.env.example`.

## État Terraform distant et AKS

Le backend Azure Blob doit être créé une fois avant le premier `terraform init`. Choisir un nom de compte de stockage unique, créer un groupe de ressources dédié et un conteneur `tfstate`, attribuer au compte Azure qui exécute Terraform le rôle `Storage Blob Data Contributor`, puis copier `infra/terraform/backend.hcl.example` vers `infra/terraform/backend.hcl` et remplacer le nom d'exemple. Le fichier local `backend.hcl` est ignoré par Git. Après `terraform init`, versionner le fichier `.terraform.lock.hcl` généré afin de fixer les versions des fournisseurs Terraform.

Dans PowerShell, à la racine du dépôt :

```powershell
Set-Location C:\Users\HP\Desktop\MarketSense-DevOps\infra\terraform
Copy-Item terraform.tfvars.example terraform.tfvars
Copy-Item backend.hcl.example backend.hcl
az login
az account set --subscription <ID_ABONNEMENT>
```

Remplacer les valeurs d'exemple, vérifier le coût, puis créer l'environnement de staging :

```powershell
terraform init -backend-config=backend.hcl
terraform workspace new staging
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

Pour le premier environnement, laisser `shared_acr_name` vide : Terraform crée le registre. Pour les suivants, renseigner `shared_acr_name` et `shared_acr_resource_group_name` avec le nom et le groupe de ressources de ce registre. Adapter `environment` dans `terraform.tfvars`, créer un nouvel espace de travail (`dev`, `test`, `staging` ou `prod`) et examiner le plan avant de l'appliquer. Chaque espace de travail possède un état distant distinct, son propre cluster AKS et autorise son identité de nœud à extraire les images du registre partagé.

Une fois les noms de cluster, groupe de ressources et registre obtenus :

```powershell
terraform output
az aks get-credentials --resource-group <GROUPE_AZURE> --name <CLUSTER_AKS> --admin
```

## Configuration GitHub requise

Créer les environnements GitHub `staging` et `production`. Dans `production`, activer les réviseurs requis afin qu'un déploiement depuis `main` attende une approbation. Ajouter les variables de dépôt :

- `ACR_NAME` : nom du registre Azure.
- `ACR_LOGIN_SERVER` : sortie `acr_login_server` de Terraform, sans `https://`.

Dans l'environnement GitHub `staging`, ajouter les secrets `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` et `AZURE_SUBSCRIPTION_ID` pour l'identité fédérée qui publie les images dans ACR. Dans chacun des environnements `staging` et `production`, ajouter les secrets :

- `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID` : identité Azure fédérée GitHub Actions.
- `PG_PASSWORD` : mot de passe PostgreSQL composé uniquement de lettres et chiffres, au moins 24 caractères.
- `JWT_SECRET` et `AI_INTERNAL_TOKEN` : chaînes aléatoires fortes et distinctes.
- `GRAFANA_ADMIN_PASSWORD` : mot de passe fort.
- `GEMINI_API_KEY` : optionnel ; requis pour les analyses Gemini.
- `SLACK_WEBHOOK_URL` : optionnel ; active l'envoi des alertes Alertmanager au canal Slack `#marketsense-alerts`.

Ajouter dans chaque environnement les variables `AKS_NAME` et `AKS_RESOURCE_GROUP` correspondant au cluster concerné. Ajouter `INGRESS_HOST` et `CERT_MANAGER_EMAIL` si un domaine contrôlé par l'étudiant est disponible ; son enregistrement DNS doit pointer vers l'adresse publique du contrôleur ingress pour obtenir le certificat Let's Encrypt. Sans domaine, l'application reste accessible en HTTP et l'exigence TLS n'est pas remplie. L'identité fédérée doit avoir les droits ACR pour publier les images et les droits AKS pour déployer. Configurer les sujets fédérés GitHub OIDC pour le dépôt et les environnements `staging`/`production`.

## Vérification des déploiements et retour arrière

Après le pipeline, consulter les déploiements GitHub Actions et l'adresse publique créée par ingress-nginx :

```bash
kubectl get pods,svc,ingress -n marketsense-staging
kubectl get hpa -n marketsense-staging
kubectl get prometheusrule -n monitoring
```

Grafana est installé dans `monitoring`; les sondes HTTP mesurent les endpoints de l'application et les alertes couvrent les réponses lentes/indisponibles, les erreurs serveur, les redémarrages, les réplicas indisponibles et l'utilisation CPU des nœuds. Pour recevoir les alertes dans Slack, définir `SLACK_WEBHOOK_URL` comme secret GitHub de chaque environnement puis relancer le workflow. L'accès Grafana doit se faire via un port-forward local ou un ingress protégé, pas par une exposition publique sans authentification TLS.

Pour revenir à une version Helm antérieure :

```bash
helm history marketsense -n marketsense-staging
helm rollback marketsense <REVISION> -n marketsense-staging --wait --timeout 4m
```

La base PostgreSQL garde son PVC lors d'une mise à niveau applicative. Faire une sauvegarde avant toute suppression d'environnement.

## Réglages du dépôt à faire sur GitHub

- Protéger `main` : pull request obligatoire, pipeline réussi et interdiction de push direct.
- Protéger `develop` : pull request et pipeline réussi.
- Activer la publication GitHub Actions avec OIDC et les rôles Azure ci-dessus.
- Examiner les résultats CodeQL et Trivy. Le pipeline bloque sur une vulnérabilité critique détectée dans les images.

Le fichier `marketsense_pre_007.dump` est déjà suivi par Git. Le `.gitignore` ne le retire pas de l'historique ; vérifier qu'il ne contient pas de données privées avant de publier le dépôt.
