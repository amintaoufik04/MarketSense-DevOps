# Guide DevOps MarketSense

## Architecture et outils

Le dépôt utilise GitHub et GitHub Actions, Docker/ACR, Terraform, Ansible, K3s, Prometheus, Grafana, Loki et Grafana Alloy.

- `develop` construit et publie les images puis déploie staging.
- `main` construit et publie les images puis demande l'approbation de l'environnement GitHub `production` avant le déploiement.
- Terraform crée un groupe de ressources, un réseau, un registre ACR partagé et une VM Ubuntu hébergeant K3s. Le module `infra/terraform/modules/platform` est réutilisable par environnement.
- Ansible installe ingress-nginx, Prometheus/Grafana et Loki/Alloy, puis déploie l'application Helm.
- PostgreSQL utilise un volume persistant Kubernetes. Chaque environnement utilise un espace de noms et un état Terraform distincts.

## Prérequis à installer localement

1. Docker Desktop.
2. Azure CLI, Terraform, `kubectl` et Helm dans PowerShell. WSL/Ubuntu n'est pas nécessaire.
3. Un abonnement Azure avec quota pour une VM dans la région choisie.
4. Les droits Azure nécessaires pour créer les ressources et modifier temporairement la règle SSH du NSG pendant un déploiement.

Dans PowerShell, tu peux installer les outils avec WinGet :

```powershell
winget install --exact --id Microsoft.AzureCLI
winget install --exact --id Hashicorp.Terraform
winget install --exact --id Kubernetes.kubectl
winget install --exact --id Helm.Helm
```

Ferme puis rouvre PowerShell, et vérifie `az version`, `terraform version`, `kubectl version --client` et `helm version --short`. Si WinGet n'est pas disponible, utilise l'installateur MSI Azure CLI et les procédures Windows officielles pour les autres outils.

Ansible n'a pas besoin d'être installé sur ton PC pour le parcours prévu : le workflow GitHub Actions l'installe sur son runner Linux et lance le déploiement. La collection `kubernetes.core` est épinglée à la version 6.6.0 pour prendre en charge le Helm 4 du projet. Lancer manuellement le playbook depuis Windows demanderait WSL ou un conteneur Linux.

La VM K3s, l'ACR, l'adresse IP publique et les disques persistants peuvent entraîner des frais. Vérifier le prix dans la région et le quota VM avant `terraform apply`. Pour arrêter les coûts après la démonstration, exécuter `terraform destroy` dans chaque espace de travail après avoir sauvegardé les données voulues.

## Premier démarrage local

À la racine du dépôt :

```powershell
docker compose up -d --build
docker compose ps
```

L'application est accessible sur `http://localhost:5173`. Les variables API optionnelles sont documentées dans `.env.example`.

## État Terraform distant et K3s

Le backend Azure Blob doit être créé une fois avant le premier `terraform init`. Choisir un nom de compte de stockage unique, créer un groupe de ressources dédié et un conteneur `tfstate`, attribuer au compte Azure qui exécute Terraform le rôle `Storage Blob Data Contributor`, puis copier `infra/terraform/backend.hcl.example` vers `infra/terraform/backend.hcl` et remplacer le nom d'exemple. Le fichier local `backend.hcl` est ignoré par Git. Après `terraform init`, versionner le fichier `.terraform.lock.hcl` généré afin de fixer les versions des fournisseurs Terraform.

Dans l'espace `staging`, les premiers essais ont déjà créé le groupe de ressources, le réseau virtuel et ACR, mais le réseau et ACR ne figurent pas dans l'état Terraform. Avant le nouveau plan, importer ces deux ressources déjà existantes pour éviter une collision :

```bash
terraform workspace select staging
terraform import module.platform.azurerm_virtual_network.main "/subscriptions/5b218be9-11c7-4ab5-8a1c-d74f38a534ce/resourceGroups/marketsense-staging-ls87y-rg/providers/Microsoft.Network/virtualNetworks/marketsense-staging-ls87y-vnet"
terraform import 'module.platform.azurerm_container_registry.main[0]' "/subscriptions/5b218be9-11c7-4ab5-8a1c-d74f38a534ce/resourceGroups/marketsense-staging-ls87y-rg/providers/Microsoft.ContainerRegistry/registries/marketsensestagingls87y"
```

Si l'import du sous-réseau est demandé parce qu'il existe déjà, vérifier son nom avec `az network vnet subnet list -g marketsense-staging-ls87y-rg --vnet-name marketsense-staging-ls87y-vnet -o table`, puis l'importer à l'adresse `module.platform.azurerm_subnet.aks` avec son ID Azure complet. Si un import indique que la ressource est déjà dans l'état, ne pas le répéter.

Dans PowerShell, à la racine du dépôt :

```powershell
Set-Location C:\Users\HP\Desktop\MarketSense-DevOps\infra\terraform
Copy-Item terraform.tfvars.example terraform.tfvars
Copy-Item backend.hcl.example backend.hcl
az login
az account set --subscription <ID_ABONNEMENT>
```

Générer avant le plan une paire de clés ed25519 pour la VM. Copier la clé publique dans `ssh_public_key` de `terraform.tfvars` et conserver la clé privée comme secret GitHub `K3S_SSH_PRIVATE_KEY` :

```bash
ssh-keygen -t ed25519 -C marketsense-k3s -f ~/.ssh/marketsense-k3s -N ""
cat ~/.ssh/marketsense-k3s.pub
cat ~/.ssh/marketsense-k3s
```

Remplacer les valeurs d'exemple, vérifier le coût, puis créer l'environnement de staging :

```powershell
terraform init -backend-config=backend.hcl
terraform workspace new staging
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars
```

Garder la clé privée dans GitHub Secrets uniquement. Le workflow ouvre temporairement l'accès SSH depuis l'adresse du runner GitHub et supprime la règle NSG après le déploiement.

Pour le premier environnement, laisser `shared_acr_name` vide : Terraform crée le registre. Pour les suivants, renseigner `shared_acr_name` et `shared_acr_resource_group_name` avec le nom et le groupe de ressources de ce registre. Adapter `environment` dans `terraform.tfvars`, créer un nouvel espace de travail (`dev`, `test`, `staging` ou `prod`) et examiner le plan avant de l'appliquer. Chaque espace de travail possède un état distant distinct et une VM K3s.

Une fois les sorties Terraform obtenues :

```powershell
terraform output
```

## Configuration GitHub requise

Créer les environnements GitHub `staging` et `production`. Dans `production`, activer les réviseurs requis afin qu'un déploiement depuis `main` attende une approbation. Ajouter les variables de dépôt :

- `ACR_NAME` : nom du registre Azure.
- `ACR_LOGIN_SERVER` : sortie `acr_login_server` de Terraform, sans `https://`.
- `K3S_RESOURCE_GROUP`, `K3S_VM_NAME`, `K3S_PUBLIC_IP` et `K3S_NSG_NAME` : sorties Terraform du serveur K3s.

Dans l'environnement GitHub `staging`, ajouter les secrets `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` et `AZURE_SUBSCRIPTION_ID` pour l'identité fédérée qui publie les images dans ACR. Dans chacun des environnements `staging` et `production`, ajouter les secrets :

- `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID` : identité Azure fédérée GitHub Actions.
- `PG_PASSWORD` : mot de passe PostgreSQL composé uniquement de lettres et chiffres, au moins 24 caractères.
- `JWT_SECRET` et `AI_INTERNAL_TOKEN` : chaînes aléatoires fortes et distinctes.
- `GRAFANA_ADMIN_PASSWORD` : mot de passe fort.
- `K3S_SSH_PRIVATE_KEY` : clé privée ed25519 utilisée par `azureuser` sur la VM K3s.
- `GEMINI_API_KEY` : optionnel ; requis pour les analyses Gemini.
- `SLACK_WEBHOOK_URL` : optionnel ; active l'envoi des alertes Alertmanager au canal Slack `#marketsense-alerts`.

Les environnements GitHub `staging` et `production` peuvent cibler la même VM K3s : Ansible les sépare dans des namespaces distincts. Ajouter `INGRESS_HOST` et `CERT_MANAGER_EMAIL` si un domaine contrôlé par l'étudiant est disponible ; son enregistrement DNS doit pointer vers `k3s_fqdn` pour obtenir le certificat Let's Encrypt. Sans domaine, l'application reste accessible en HTTP et l'exigence TLS n'est pas remplie. L'identité fédérée du job images doit pouvoir publier dans ACR. Celle de chaque job deploy doit pouvoir lire les images dans ACR et créer/supprimer des règles NSG pour l'accès SSH temporaire. Configurer les sujets fédérés GitHub OIDC pour le dépôt et les environnements `staging`/`production`.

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
