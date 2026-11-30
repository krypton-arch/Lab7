param(
  [ValidateSet("staging", "production")]
  [string]$Environment = "staging",
  [string]$AppVersion = "1.0.0",
  [ValidateSet("auto", "docker", "artifact")]
  [string]$Mode = "auto",
  [int]$Port = 0
)

$ErrorActionPreference = "Stop"

if ($Port -eq 0) {
  $Port = if ($Environment -eq "production") { 3000 } else { 3001 }
}

$RootDir = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$DeployDir = Join-Path $RootDir ".deployments\$Environment"
$ContainerName = "lab7-cicd-$Environment"
$ImageName = "lab7-cicd-demo:$AppVersion"

if ($Mode -eq "auto") {
  $dockerReady = $false
  if (Get-Command docker -ErrorAction SilentlyContinue) {
    try {
      docker info *> $null
      if ($LASTEXITCODE -eq 0) { $dockerReady = $true }
    } catch { }
  }
  $Mode = if ($dockerReady) { "docker" } else { "artifact" }
}

Write-Host "Deploying version=$AppVersion to environment=$Environment (mode=$Mode, port=$Port)"

function Test-AppHealth {
  param([int]$TargetPort)
  $url = "http://127.0.0.1:$TargetPort/health"
  for ($i = 1; $i -le 15; $i++) {
    try {
      $resp = Invoke-RestMethod -Uri $url -Method Get -TimeoutSec 2
      if ($resp.status -eq "healthy") {
        Write-Host "Health check passed on attempt $i`: $($resp | ConvertTo-Json -Compress)"
        return $true
      }
    } catch { }
    Start-Sleep -Seconds 1
  }
  return $false
}

if ($Mode -eq "docker") {
  docker image inspect $ImageName *> $null
  if ($LASTEXITCODE -ne 0) {
    docker build -t $ImageName $RootDir
    if ($LASTEXITCODE -ne 0) { throw "Docker build failed." }
  }

  docker rm -f $ContainerName *> $null
  docker run -d `
    --name $ContainerName `
    -p "$Port`:3000" `
    -e "APP_ENV=$Environment" `
    -e "APP_VERSION=$AppVersion" `
    -e "PORT=3000" `
    --restart unless-stopped `
    $ImageName | Out-Null

  if (-not (Test-AppHealth -TargetPort $Port)) {
    docker rm -f $ContainerName *> $null
    throw "Health check failed for Docker deployment on port $Port."
  }
} else {
  $distPath = Join-Path $RootDir "dist"
  if (-not (Test-Path $distPath)) {
    $env:APP_VERSION = $AppVersion
    node (Join-Path $RootDir "scripts\build.js")
    if ($LASTEXITCODE -ne 0) { throw "Build script failed." }
  }

  New-Item -ItemType Directory -Path $DeployDir -Force | Out-Null
  $pidFile = Join-Path $DeployDir "app.pid"
  if (Test-Path $pidFile) {
    $oldPid = Get-Content $pidFile -ErrorAction SilentlyContinue
    if ($oldPid) {
      Stop-Process -Id ([int]$oldPid) -Force -ErrorAction SilentlyContinue
      Start-Sleep -Seconds 1
    }
  }

  $currentDir = Join-Path $DeployDir "current"
  if (Test-Path $currentDir) { Remove-Item -Recurse -Force $currentDir }
  Copy-Item -Recurse -Force $distPath $currentDir

  $env:APP_ENV = $Environment
  $env:APP_VERSION = $AppVersion
  $env:PORT = "$Port"
  $stdoutLog = Join-Path $DeployDir "app.out.log"
  $stderrLog = Join-Path $DeployDir "app.err.log"

  $proc = Start-Process -FilePath "node" `
    -ArgumentList "src/server.js" `
    -WorkingDirectory $currentDir `
    -RedirectStandardOutput $stdoutLog `
    -RedirectStandardError $stderrLog `
    -PassThru

  Set-Content -Path $pidFile -Value $proc.Id

  if (-not (Test-AppHealth -TargetPort $Port)) {
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
    throw "Health check failed for artifact deployment on port $Port."
  }
}

Write-Host "Deployment to $Environment succeeded."
