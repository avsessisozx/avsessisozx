# Profil sayfasını üretir: projeler.json -> kartlar/simge/*.svg + README.md
# Her projenin son sürümü GitHub'dan okunur. GitHub Actions her gün çalıştırır; elle de çalıştırılabilir:
#   powershell -ExecutionPolicy Bypass -File araclar\kartlari-uret.ps1
# Yeni proje eklemek için yalnızca projeler.json'a bir satır ekleyin.

$ErrorActionPreference = 'Stop'
$kok = Split-Path -Parent $PSScriptRoot
$kullanici = 'avsessisozx'
$utf8 = New-Object System.Text.UTF8Encoding $false

function Yaz-Dosya([string]$yol, [string]$metin) { [IO.File]::WriteAllText($yol, $metin, $utf8) }
function Kacir([string]$s) { $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;') }

$veri = [IO.File]::ReadAllText((Join-Path $kok 'projeler.json'), $utf8) | ConvertFrom-Json

# ---------------- Renkler ----------------
$platformRenk = @{
    android = @{ ad = 'Android';           acik = @('#EAF3DE', '#3B6D11', '#27500A'); koyu = @('#173404', '#97C459', '#C0DD97') }
    windows = @{ ad = 'Windows';           acik = @('#E6F1FB', '#185FA5', '#0C447C'); koyu = @('#042C53', '#85B7EB', '#B5D4F4') }
    ikisi   = @{ ad = 'Android + Windows'; acik = @('#EEEDFE', '#534AB7', '#3C3489'); koyu = @('#26215C', '#AFA9EC', '#CECBF6') }
}
$tema = @{
    acik = @{ zemin = '#ffffff'; cizgi = '#d0d7de'; baslik = '#1f2328'; metin = '#59636e'; surumZ = '#F1EFE8'; surumY = '#444441'; onZ = '#FAEEDA'; onY = '#633806' }
    koyu = @{ zemin = '#151b23'; cizgi = '#3d444d'; baslik = '#f0f6fc'; metin = '#9198a1'; surumZ = '#262c36'; surumY = '#D3D1C7'; onZ = '#412402'; onY = '#FAC775' }
}
$yazi = "-apple-system,BlinkMacSystemFont,'Segoe UI','Noto Sans',Helvetica,Arial,sans-serif"

# ---------------- Yardımcılar ----------------
function Ikon-Ic([string]$ad) {
    $yol = Join-Path $kok "kartlar/ikonlar/$ad.svg"
    if (-not (Test-Path $yol)) { return '' }
    $s = [IO.File]::ReadAllText($yol, $utf8)
    $s = [regex]::Replace($s, '(?s)^.*?<svg[^>]*>', '')
    $s = $s -replace '</svg>\s*$', ''
    $s = $s -replace '<path stroke="none" d="M0 0h24v24H0z" fill="none"\s*/>', ''
    return $s.Trim()
}

function Satirlara-Bol([string]$metin, [int]$en, [int]$adet) {
    $kelimeler = $metin -split '\s+'
    $satirlar = New-Object System.Collections.Generic.List[string]
    $satir = ''
    foreach ($k in $kelimeler) {
        $aday = if ($satir) { "$satir $k" } else { $k }
        if ($aday.Length -gt $en -and $satir) { $satirlar.Add($satir); $satir = $k } else { $satir = $aday }
    }
    if ($satir) { $satirlar.Add($satir) }
    if ($satirlar.Count -gt $adet) {
        $kes = $satirlar.GetRange(0, $adet)
        $son = $kes[$adet - 1]
        if ($son.Length -gt $en - 1) { $son = $son.Substring(0, $en - 1) }
        $kes[$adet - 1] = $son.TrimEnd(' ', ',', ';', ':') + '…'
        return $kes
    }
    return $satirlar
}

function Hap([double]$x, [double]$y, [string]$metin, [string]$zemin, [string]$renk) {
    $g = [math]::Round($metin.Length * 6.6 + 18)
    $s = "<rect x='$x' y='$y' width='$g' height='22' rx='11' fill='$zemin'/>" +
         "<text x='$($x + $g / 2)' y='$($y + 15)' text-anchor='middle' font-size='11.5' font-weight='600' fill='$renk'>$(Kacir $metin)</text>"
    return @{ svg = $s; genislik = $g }
}

function Surum-Oku([string]$repo) {
    $basliklar = @{ 'User-Agent' = 'profil-kartlari'; 'Accept' = 'application/vnd.github+json' }
    if ($env:GITHUB_TOKEN) { $basliklar['Authorization'] = "Bearer $($env:GITHUB_TOKEN)" }
    try {
        $r = Invoke-RestMethod -Uri "https://api.github.com/repos/$kullanici/$repo/releases?per_page=1" -Headers $basliklar
        if ($r -and $r.Count -gt 0) { return @{ etiket = $r[0].tag_name; on = [bool]$r[0].prerelease; tarih = [datetime]$r[0].published_at } }
        return @{ etiket = $null; on = $false; tarih = $null }
    }
    catch { Write-Warning "$repo sürümü okunamadı: $($_.Exception.Message)"; return $null }
}

function Simge([object]$p, [string]$platform) {
    # Gerçek uygulama ikonu yoksa: platform renginde yuvarlak zemin üstünde beyaz çizgi ikon
    $renk = $platformRenk[$platform].acik[1]
    return "<svg xmlns='http://www.w3.org/2000/svg' width='96' height='96' viewBox='0 0 96 96'>" +
           "<circle cx='48' cy='48' r='48' fill='$renk'/>" +
           "<g transform='translate(24 24) scale(2)' fill='none' stroke='#ffffff' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'>$(Ikon-Ic $p.ikon)</g></svg>"
}

function Simge-Yolu([object]$p) {
    if (Test-Path (Join-Path $kok "kartlar/uygulama/$($p.repo).png")) { return "kartlar/uygulama/$($p.repo).png" }
    return "kartlar/simge/$($p.repo).svg"
}

# ---------------- Üretim ----------------
$simgeKlasoru = Join-Path $kok 'kartlar/simge'
if (-not (Test-Path $simgeKlasoru)) { New-Item -ItemType Directory -Path $simgeKlasoru | Out-Null }
$platformAdi = @{ android = '📱 Android'; windows = '💻 Windows'; ikisi = '📱 💻 Android and Windows' }

$tumu = New-Object System.Collections.Generic.List[object]
foreach ($b in $veri.bolumler) {
    foreach ($p in $b.projeler) {
        $surum = Surum-Oku $p.repo
        if ($null -eq $surum) { $surum = @{ etiket = $null; on = $false; tarih = $null; hata = $true } }
        Yaz-Dosya (Join-Path $simgeKlasoru "$($p.repo).svg") (Simge $p $b.platform)
        $tumu.Add([pscustomobject]@{ p = $p; platform = $b.platform; bolum = $b.baslik; surum = $surum })
        Write-Host "  $($p.ad): $($surum.etiket)$(if ($surum.on) { ' (ön sürüm)' })"
    }
}

function Surum-Metni($s) {
    if ($s.hata) { return '' }
    if (-not $s.etiket) { return '<sub>in development</sub>' }
    $m = "<code>$(Kacir $s.etiket)</code>"
    if ($s.on) { $m += ' <sub>pre-release</sub>' }
    return $m
}

# Öne çıkanlar: ekran görüntüsü + ikon + açıklama
$one = New-Object System.Text.StringBuilder
[void]$one.AppendLine('<table><tr>')
foreach ($repo in $veri.one_cikanlar) {
    $x = $tumu | Where-Object { $_.p.repo -eq $repo } | Select-Object -First 1
    if (-not $x) { continue }
    $u = "https://github.com/$kullanici/$repo"
    [void]$one.AppendLine("<td width=`"33%`" valign=`"top`" align=`"center`">")
    [void]$one.AppendLine("<a href=`"$u`"><img src=`"kartlar/ekran/$repo.png`" width=`"200`" alt=`"Screenshot of $(Kacir $x.p.ad)`"></a><br><br>")
    [void]$one.AppendLine("<a href=`"$u`"><img src=`"$(Simge-Yolu $x.p)`" width=`"28`" align=`"absmiddle`"> <b>$(Kacir $x.p.ad)</b></a><br>")
    [void]$one.AppendLine("<sub>$(Kacir $x.p.aciklama)</sub><br><br>")
    $indir = if ($x.surum.etiket) { "<a href=`"$u/releases/latest`">⬇️ Download</a> · $(Surum-Metni $x.surum)" } else { Surum-Metni $x.surum }
    [void]$one.AppendLine("$indir")
    [void]$one.AppendLine('</td>')
}
[void]$one.AppendLine('</tr></table>')

# Tüm projeler: sıkı tablo, bölüm bölüm
$liste = New-Object System.Text.StringBuilder
[void]$liste.AppendLine('<table>')
$sonBolum = ''
foreach ($x in $tumu) {
    if ($x.bolum -ne $sonBolum) {
        [void]$liste.AppendLine("<tr><th colspan=`"3`" align=`"left`">$($platformAdi[$x.platform])</th></tr>")
        $sonBolum = $x.bolum
    }
    $u = "https://github.com/$kullanici/$($x.p.repo)"
    $surumHucre = if ($x.surum.etiket) { "<a href=`"$u/releases/latest`">$(Surum-Metni $x.surum)</a>" } else { Surum-Metni $x.surum }
    [void]$liste.AppendLine("<tr><td width=`"44`"><a href=`"$u`"><img src=`"$(Simge-Yolu $x.p)`" width=`"36`"></a></td><td><a href=`"$u`"><b>$(Kacir $x.p.ad)</b></a><br><sub>$(Kacir $x.p.aciklama)</sub></td><td align=`"right`" nowrap>$surumHucre</td></tr>")
}
[void]$liste.AppendLine('</table>')

# Son sürümler (en yeni 5)
$aylar = @('', 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December')
$son = New-Object System.Text.StringBuilder
foreach ($x in ($tumu | Where-Object { $_.surum.tarih } | Sort-Object { $_.surum.tarih } -Descending | Select-Object -First 5)) {
    $t = $x.surum.tarih.ToUniversalTime().AddHours(3)
    [void]$son.AppendLine("- **[$($x.p.ad) $($x.surum.etiket)](https://github.com/$kullanici/$($x.p.repo)/releases/tag/$($x.surum.etiket))** · $($aylar[$t.Month]) $($t.Day), $($t.Year)")
}

# "Looking for..." bölümü: sorun -> proje (arama motorları ve ziyaretçiler için)
$ara = New-Object System.Text.StringBuilder
foreach ($a in $veri.arayanlar) {
    $u = if ($a.repo) { "https://github.com/$kullanici/$($a.repo)" } else { $a.url }
    [void]$ara.AppendLine("- **$(Kacir $a.soru)** → [$(Kacir $a.ad)]($u): $(Kacir $a.cevap)")
}
$araBolum = if ($ara.Length -gt 0) { "## 🔎 Looking for one of these?`n`n$($ara.ToString().Trim())`n`n" } else { '' }

$toplam = $tumu.Count
$readme = @"
<p align="center"><img src="kartlar/vitrin.png" width="100%" alt="Screenshots of OpenPlayer, Telemet, MotoRota, LanBeam, Eski Kamera, K55 Kontrol and Ekran Işık Kontrol"></p>

<h1 align="center">Apps I build for my own needs</h1>

<p align="center">$($veri.giris)</p>

## ⭐ Featured

$($one.ToString().Trim())

$($araBolum)## 🆕 Latest releases

$($son.ToString().Trim())

## 🗂️ All projects ($toplam)

$($liste.ToString().Trim())

---

<sub>Version numbers update automatically every day. Download the apps only from the release pages of this account.</sub>
"@
Yaz-Dosya (Join-Path $kok 'README.md') ($readme.Replace("`r`n", "`n") + "`n")
Write-Host "Tamam: $toplam proje, README.md yazıldı."
