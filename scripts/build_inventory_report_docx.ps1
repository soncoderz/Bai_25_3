$ErrorActionPreference = 'Stop'

$rootDir = Split-Path -Parent $PSScriptRoot
$manifestPath = Join-Path $rootDir 'docs\report-data\inventory-demo-run.json'
$screenshotDir = Join-Path $rootDir 'docs\screenshots'
$outputPath = Join-Path $rootDir 'docs\inventory-api-postman-report.docx'
$tempDir = Join-Path $rootDir 'docs\.docx-build'
$zipPath = Join-Path $rootDir 'docs\inventory-api-postman-report.zip'

function Escape-Xml {
    param([string]$Value)

    if ($null -eq $Value) {
        return ''
    }

    return $Value.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;').Replace("'", '&apos;')
}

function Write-Utf8File {
    param(
        [string]$Path,
        [string]$Content
    )

    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $encoding)
}

function New-TextParagraph {
    param(
        [string]$Text,
        [int]$Size = 22,
        [switch]$Bold,
        [int]$After = 120
    )

    $safeText = Escape-Xml $Text
    $boldXml = if ($Bold) { '<w:b/>' } else { '' }

    return @"
<w:p>
  <w:pPr>
    <w:spacing w:after="$After"/>
  </w:pPr>
  <w:r>
    <w:rPr>
      <w:sz w:val="$Size"/>
      <w:szCs w:val="$Size"/>
      $boldXml
    </w:rPr>
    <w:t xml:space="preserve">$safeText</w:t>
  </w:r>
</w:p>
"@
}

function New-ImageParagraph {
    param(
        [int]$RelationshipIndex,
        [int]$PictureId,
        [string]$FileName
    )

    $safeName = Escape-Xml $FileName
    $embedId = "rId$RelationshipIndex"
    $cx = 5852160
    $cy = 3901440

    return @"
<w:p>
  <w:r>
    <w:drawing>
      <wp:inline distT="0" distB="0" distL="0" distR="0" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing">
        <wp:extent cx="$cx" cy="$cy"/>
        <wp:effectExtent l="0" t="0" r="0" b="0"/>
        <wp:docPr id="$PictureId" name="Picture $PictureId"/>
        <wp:cNvGraphicFramePr>
          <a:graphicFrameLocks noChangeAspect="1" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"/>
        </wp:cNvGraphicFramePr>
        <a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
          <a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">
            <pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
              <pic:nvPicPr>
                <pic:cNvPr id="$PictureId" name="$safeName"/>
                <pic:cNvPicPr/>
              </pic:nvPicPr>
              <pic:blipFill>
                <a:blip r:embed="$embedId"/>
                <a:stretch>
                  <a:fillRect/>
                </a:stretch>
              </pic:blipFill>
              <pic:spPr>
                <a:xfrm>
                  <a:off x="0" y="0"/>
                  <a:ext cx="$cx" cy="$cy"/>
                </a:xfrm>
                <a:prstGeom prst="rect">
                  <a:avLst/>
                </a:prstGeom>
              </pic:spPr>
            </pic:pic>
          </a:graphicData>
        </a:graphic>
      </wp:inline>
    </w:drawing>
  </w:r>
</w:p>
"@
}

if (-not (Test-Path $manifestPath)) {
    throw "Manifest not found: $manifestPath"
}

$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json

if (Test-Path $tempDir) {
    Remove-Item $tempDir -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $tempDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $tempDir '_rels') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $tempDir 'docProps') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $tempDir 'word') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $tempDir 'word\_rels') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $tempDir 'word\media') | Out-Null

$bodyParts = New-Object System.Collections.Generic.List[string]
$relationshipParts = New-Object System.Collections.Generic.List[string]

$relationshipParts.Add('<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>')

$bodyParts.Add((New-TextParagraph -Text 'INVENTORY API TEST REPORT' -Size 32 -Bold -After 160))
$bodyParts.Add((New-TextParagraph -Text 'This report contains image evidence generated from the Postman-style request pages and live API responses.' -Size 20 -After 120))
$bodyParts.Add((New-TextParagraph -Text "Generated at: $($manifest.generatedAt)" -Size 20 -After 120))
$bodyParts.Add((New-TextParagraph -Text "Base URL used in the demo: $($manifest.baseUrl)" -Size 20 -After 240))

$imageCounter = 0
foreach ($step in $manifest.steps) {
    $imageCounter++
    $imageName = "$($step.pageFile -replace '\.html$', '.png')"
    $sourceImage = Join-Path $screenshotDir $imageName

    if (-not (Test-Path $sourceImage)) {
        throw "Screenshot not found: $sourceImage"
    }

    $targetImage = "image$imageCounter.png"
    Copy-Item $sourceImage (Join-Path $tempDir "word\media\$targetImage") -Force

    $relationshipId = $imageCounter + 1
    $relationshipParts.Add("<Relationship Id=`"rId$relationshipId`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/image`" Target=`"media/$targetImage`"/>")

    $bodyParts.Add((New-TextParagraph -Text $step.title -Size 26 -Bold -After 80))
    $bodyParts.Add((New-TextParagraph -Text "$($step.method) $($step.url)" -Size 18 -After 120))
    $bodyParts.Add((New-ImageParagraph -RelationshipIndex $relationshipId -PictureId $imageCounter -FileName $targetImage))

    if ($imageCounter -lt $manifest.steps.Count) {
        $bodyParts.Add('<w:p><w:r><w:br w:type="page"/></w:r></w:p>')
    }
}

$documentXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:wpc="http://schemas.microsoft.com/office/word/2010/wordprocessingCanvas"
            xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006"
            xmlns:o="urn:schemas-microsoft-com:office:office"
            xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
            xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math"
            xmlns:v="urn:schemas-microsoft-com:vml"
            xmlns:wp14="http://schemas.microsoft.com/office/word/2010/wordprocessingDrawing"
            xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"
            xmlns:w10="urn:schemas-microsoft-com:office:word"
            xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
            xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml"
            xmlns:wpg="http://schemas.microsoft.com/office/word/2010/wordprocessingGroup"
            xmlns:wpi="http://schemas.microsoft.com/office/word/2010/wordprocessingInk"
            xmlns:wne="http://schemas.microsoft.com/office/word/2006/wordml"
            xmlns:wps="http://schemas.microsoft.com/office/word/2010/wordprocessingShape"
            mc:Ignorable="w14 wp14">
  <w:body>
$($bodyParts -join "`n")
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720" w:header="708" w:footer="708" w:gutter="0"/>
    </w:sectPr>
  </w:body>
</w:document>
"@

$documentRelsXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
$($relationshipParts -join "`n")
</Relationships>
"@

$stylesXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:docDefaults>
    <w:rPrDefault>
      <w:rPr>
        <w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="Calibri" w:cs="Calibri"/>
      </w:rPr>
    </w:rPrDefault>
  </w:docDefaults>
</w:styles>
"@

$contentTypesXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Default Extension="png" ContentType="image/png"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
  <Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
  <Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
  <Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>
</Types>
"@

$rootRelsXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
  <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
</Relationships>
"@

$createdIso = [DateTime]::UtcNow.ToString("s") + "Z"
$coreXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties"
                   xmlns:dc="http://purl.org/dc/elements/1.1/"
                   xmlns:dcterms="http://purl.org/dc/terms/"
                   xmlns:dcmitype="http://purl.org/dc/dcmitype/"
                   xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <dc:title>Inventory API Postman Report</dc:title>
  <dc:creator>Codex</dc:creator>
  <cp:lastModifiedBy>Codex</cp:lastModifiedBy>
  <dcterms:created xsi:type="dcterms:W3CDTF">$createdIso</dcterms:created>
  <dcterms:modified xsi:type="dcterms:W3CDTF">$createdIso</dcterms:modified>
</cp:coreProperties>
"@

$appXml = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"
            xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">
  <Application>Microsoft Office Word</Application>
</Properties>
"@

Write-Utf8File -Path (Join-Path $tempDir '[Content_Types].xml') -Content $contentTypesXml
Write-Utf8File -Path (Join-Path $tempDir '_rels\.rels') -Content $rootRelsXml
Write-Utf8File -Path (Join-Path $tempDir 'docProps\core.xml') -Content $coreXml
Write-Utf8File -Path (Join-Path $tempDir 'docProps\app.xml') -Content $appXml
Write-Utf8File -Path (Join-Path $tempDir 'word\document.xml') -Content $documentXml
Write-Utf8File -Path (Join-Path $tempDir 'word\styles.xml') -Content $stylesXml
Write-Utf8File -Path (Join-Path $tempDir 'word\_rels\document.xml.rels') -Content $documentRelsXml

if (Test-Path $zipPath) {
    Remove-Item $zipPath -Force
}

if (Test-Path $outputPath) {
    Remove-Item $outputPath -Force
}

Compress-Archive -Path (Join-Path $tempDir '*') -DestinationPath $zipPath
Rename-Item -Path $zipPath -NewName (Split-Path -Leaf $outputPath)

Write-Output "Created $outputPath"
