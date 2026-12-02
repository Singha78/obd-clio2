# Publie le projet sur GitHub (dépôt public), lance la compilation de l'IPA sur un Mac GitHub Actions
# puis télécharge OBDClio.ipa dans le dossier du projet.
# Usage : powershell -ExecutionPolicy Bypass -File scripts\publier.ps1
param([string]$RepoName = "obd-clio2")

$ErrorActionPreference = "Continue"
Set-Location (Split-Path -Parent $PSScriptRoot)

$gh = "C:\Program Files\GitHub CLI\gh.exe"
if (-not (Test-Path $gh)) { $gh = "gh" }

# 1. Connexion GitHub (une seule fois)
& $gh auth status *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Connexion a GitHub : suivez les instructions (code a valider dans le navigateur)." -ForegroundColor Yellow
    & $gh auth login --hostname github.com --git-protocol https --web
    if ($LASTEXITCODE -ne 0) { Write-Host "Connexion annulee." -ForegroundColor Red; exit 1 }
}
& $gh auth setup-git | Out-Null

$login = (& $gh api user --jq .login | Out-String).Trim()
$id = (& $gh api user --jq .id | Out-String).Trim()
Write-Host "Compte GitHub : $login"

# 2. Dépôt git local (adresse e-mail « noreply » de GitHub pour ne pas exposer l'e-mail personnel)
if (-not (Test-Path ".git")) { git init -b main | Out-Null }
git config user.name $login
git config user.email "$id+$login@users.noreply.github.com"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -ne 0) { git commit -m "OBD Clio : application iPhone de diagnostic OBD2 pour Clio 2" | Out-Null }

# 3. Création du dépôt public et envoi
& $gh repo view "$login/$RepoName" *> $null
if ($LASTEXITCODE -ne 0) {
    & $gh repo create $RepoName --public --source . --remote origin --push --description "Application iPhone de diagnostic OBD2 pour Renault Clio 2"
} else {
    $remotes = git remote
    if ($remotes -notcontains "origin") { git remote add origin "https://github.com/$login/$RepoName.git" }
    git push -u origin main
}
if ($LASTEXITCODE -ne 0) { Write-Host "Envoi vers GitHub impossible." -ForegroundColor Red; exit 1 }

# 4. Suivi de la compilation
Write-Host "Compilation en cours sur GitHub Actions (5 a 10 minutes)..." -ForegroundColor Yellow
Start-Sleep -Seconds 10
$runId = (& $gh run list --repo "$login/$RepoName" --workflow build.yml --limit 1 --json databaseId --jq ".[0].databaseId" | Out-String).Trim()
& $gh run watch $runId --repo "$login/$RepoName" --exit-status
if ($LASTEXITCODE -ne 0) {
    Write-Host "La compilation a echoue. Erreurs :" -ForegroundColor Red
    & $gh run view $runId --repo "$login/$RepoName" --log-failed
    exit 1
}

# 5. Téléchargement de l'IPA
if (Test-Path ".\OBDClio.ipa") { Remove-Item ".\OBDClio.ipa" -Force }
& $gh run download $runId --repo "$login/$RepoName" -n OBDClio-ipa -D .
Write-Host ""
Write-Host "IPA prete : $((Resolve-Path .\OBDClio.ipa).Path)" -ForegroundColor Green
Write-Host "Lien direct : https://github.com/$login/$RepoName/releases/download/latest/OBDClio.ipa"
Write-Host "Ouvrez Sideloadly, branchez l'iPhone, glissez OBDClio.ipa et cliquez sur Start."
