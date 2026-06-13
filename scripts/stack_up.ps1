$ErrorActionPreference = "Stop"

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host " Telekompass & Haber Monorepo Baslatiliyor" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

$ScriptDir = $PSScriptRoot
$TelekompassRoot = Split-Path $ScriptDir -Parent
Set-Location -Path $TelekompassRoot

Write-Host "`n==> 1) Docker Compose ayaga kaldiriliyor (Postgres + Redis + Backend + ETL'ler)" -ForegroundColor Yellow
docker compose up -d
if ($LASTEXITCODE -ne 0) {
  throw (
    "docker compose basarisiz (cikis kodu $LASTEXITCODE). " +
    "Sik gorulen sebep: build sirasinda pip indirme zaman asimi (yavas ag / PyPI). " +
    "Dockerfile'larda PIP_DEFAULT_TIMEOUT buyutuldu; tekrar deneyin veya agi iyilestirip "+
    "'docker compose build --no-cache etl haber-etl backend' calistirin."
  )
}

# Resmi postgres imaji: POSTGRES_USER tanimliysa 'postgres' rolu olusturulmaz (.env: telekompass).
$PgUser = "postgres"
$EnvFile = Join-Path $TelekompassRoot ".env"
if (Test-Path $EnvFile) {
  foreach ($line in Get-Content $EnvFile) {
    if ($line -match '^\s*POSTGRES_USER\s*=\s*(.+)\s*$') {
      $PgUser = $Matches[1].Trim().Trim('"')
      break
    }
  }
}

Write-Host "`n==> 2) Postgres (telekompass_db) health check (15 deneme, 2 sn arayla)" -ForegroundColor Yellow
$ok = $false
for ($i = 0; $i -lt 15; $i++) {
  try {
    docker exec telekompass_db pg_isready -U $PgUser | Out-Null
    if ($LASTEXITCODE -eq 0) { $ok = $true; break }
  } catch { }
  Start-Sleep -Seconds 2
}
if (-not $ok) {
  throw "telekompass_db hazir degil. Lutfen kontrol edin: docker logs telekompass_db"
}

# Dosya yollari (Sen bu dosyalari scripts klasorune tasidigin icin $PSScriptRoot kullaniyoruz)
$syncSql = Join-Path $ScriptDir "telekompass_operator_haberleri_sync.sql"
$seedNews = Join-Path $ScriptDir "telekompass_operator_haberleri_demo_seed.sql"

if (-not (Test-Path $syncSql)) { throw "Kritik dosya bulunamadi: $syncSql (Lutfen db_init yerine scripts klasorunde oldugundan emin olun)" }
if (-not (Test-Path $seedNews)) { throw "Kritik dosya bulunamadi: $seedNews (Lutfen db_init yerine scripts klasorunde oldugundan emin olun)" }

Write-Host "`n==> 3) HaberProjesiDB: Sema guncellemesi (Sync) ve Demo Haberler" -ForegroundColor Yellow

Get-Content -Raw -Encoding UTF8 $syncSql | docker exec -i telekompass_db psql --set=ON_ERROR_STOP=on -U $PgUser -d HaberProjesiDB
if ($LASTEXITCODE -ne 0) { throw "SQL basarisiz oldu: telekompass_operator_haberleri_sync.sql" }
Write-Host "  -> Sema basariyla guncellendi." -ForegroundColor Green

Get-Content -Raw -Encoding UTF8 $seedNews | docker exec -i telekompass_db psql --set=ON_ERROR_STOP=on -U $PgUser -d HaberProjesiDB
if ($LASTEXITCODE -ne 0) { throw "SQL basarisiz oldu: telekompass_operator_haberleri_demo_seed.sql" }
Write-Host "  -> Demo haberler eklendi." -ForegroundColor Green

Write-Host "`n==> 4) Telekompass DB: tum_operatorler_tarifeler.csv  ice aktariliyor" -ForegroundColor Yellow
$CsvHost = Join-Path $TelekompassRoot "tum_operatorler_tarifeler.csv\tum_operatorler_tarifeler.csv"
if (-not (Test-Path $CsvHost)) {
  throw "CSV bulunamadi: $CsvHost - tarifeler icin bu dosya gerekli."
}
docker compose exec -T backend python -m app.scripts.import_csv_to_db --csv /data/tum_operatorler_tarifeler.csv
if ($LASTEXITCODE -ne 0) {
  throw "import_csv_to_db basarisiz. Log: docker compose logs backend"
}
Write-Host "  -> Tarifeler veritabanina yazildi (kaynak: CSV)." -ForegroundColor Green

Write-Host "`n==========================================" -ForegroundColor Cyan
Write-Host " TUM SISTEM BASARIYLA AYAGA KALKTI!" -ForegroundColor Green
Write-Host "------------------------------------------" -ForegroundColor Cyan
Write-Host "Backend API:      http://localhost:8000"
Write-Host "Flutter Web:      http://localhost:8000/api/v1"
Write-Host "Android Emu:      http://10.0.2.2:8000/api/v1"
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""