# Builds checklist.html (artifact format) and index.html (standalone, for GitHub Pages)
# from template.html + games.json. Always read/write explicit UTF-8: Windows PowerShell's
# Get-Content defaults to ANSI and mangles en-dashes and accented characters.
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$utf8 = [System.Text.Encoding]::UTF8
$json = $utf8.GetString([System.IO.File]::ReadAllBytes("$dir\games.json")).Trim()
$owner = $utf8.GetString([System.IO.File]::ReadAllBytes("$dir\owner-list.json")).Trim()
$html = $utf8.GetString([System.IO.File]::ReadAllBytes("$dir\template.html"))

# Badge sprites: inline each mapped PNG as a data URI so the single-file
# artifact build works too (its CSP blocks external images).
$spriteMap = $utf8.GetString([System.IO.File]::ReadAllBytes("$dir\sprite-map.json")) | ConvertFrom-Json
$spriteEntries = foreach ($p in $spriteMap.PSObject.Properties) {
    $file = "$dir\sprites\$($p.Value[0])-$($p.Value[1])"
    if (Test-Path $file) {
        $b64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($file))
        $key = $p.Name.Replace('\', '\\').Replace('"', '\"')
        "`"$key`":`"data:image/png;base64,$b64`""
    }
}
$sprites = "{" + ($spriteEntries -join ",") + "}"

# Direct Wikipedia article map for the most popular games (search fallback otherwise).
$wiki = "{}"
if (Test-Path "$dir\wiki-links.json") {
    $wiki = $utf8.GetString([System.IO.File]::ReadAllBytes("$dir\wiki-links.json")).Trim()
}

# Headline counts, so the share preview and the cover page can't drift from the data.
$games = $json | ConvertFrom-Json
$count = $games.Count.ToString("N0", [System.Globalization.CultureInfo]::InvariantCulture)
$rest = ($games.Count - 4).ToString("N0", [System.Globalization.CultureInfo]::InvariantCulture)
$plats = @($games | ForEach-Object { $_.p } | Sort-Object -Unique).Count
$html = $html.Replace("__COUNT__", $count).Replace("__PLATS__", "$plats")
$plain = New-Object System.Text.UTF8Encoding($false)
foreach ($f in "cover.html", "og.html") {
    $t = $utf8.GetString([System.IO.File]::ReadAllBytes("$dir\$f"))
    $t = $t -replace '[\d,]+ games, \d+ platforms', "$count games, $plats platforms"
    $t = $t -replace '<b>[\d,+]+</b> (games)', "<b>$count</b> `$1" -replace '<b>\d+</b> (platforms)', "<b>$plats</b> `$1"
    $t = $t -replace 'Somewhere in [\d,]+ games', "Somewhere in $count games" -replace '[\d,]+ more where those came from', "$rest more where those came from"
    [System.IO.File]::WriteAllText("$dir\$f", $t, $plain)
}

$page = $html.Replace("__GAMES_DATA__", $json).Replace("__OWNER_DATA__", $owner).Replace("__SPRITE_DATA__", $sprites).Replace("__WIKI_DATA__", $wiki)
$bom = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllText("$dir\checklist.html", $page, $bom)
[System.IO.File]::WriteAllText("$dir\index.html", "<!doctype html>`n<html lang=`"en`">`n" + $page + "`n</html>", $bom)
Write-Host "Built checklist.html and index.html (sprites: $(@($spriteEntries).Count))"
