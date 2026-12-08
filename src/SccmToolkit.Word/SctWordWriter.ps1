# VENDORED COPY. Do not edit these functions here: change them in the source and copy again.
#
# Source:  https://github.com/l2g2h/maester-secure-score  folder powershell/internal/report/word
# Commit:  e413719 (copied 2026-12-08; first copy was 16a9c22 on 2026-12-07)
# Files:   ConvertTo-MtWordText, Get-MtWordRun, Get-MtWordParagraph, Get-MtWordTable, Export-MtWordDocument
# Licence: MIT, as that repository's LICENSE (Copyright (c) 2024 Maester Team); the Word writer was added in the fork.
#
# The function names are kept exactly as in the source so the two copies can be compared line by line.
# The ONLY change made by the copy: each file's byte order mark is removed. (The first copy also had to write
# three characters as escapes and load the compression assembly for Windows PowerShell 5.1; both fixes were
# taken into the source with commit e413719, so they now arrive with the copy.)
#
# SYNC RULE (maintainer, 2026-12-07): whenever the Word writer changes in either repository, the other is told
# (handoffs/workstream-sccm-log.md and handoffs/workstream-maester-log.md, "Requests for other chats") and this
# file is copied again with the new commit named above.


function ConvertTo-MtWordText {
    <#
    .SYNOPSIS
        Escapes text for use inside a WordprocessingML part.

    .DESCRIPTION
        Removes the characters XML 1.0 does not allow and escapes the rest, so that any value read from a
        tenant can be written into a Word document without breaking the file.

    .PARAMETER Text
        The text to escape. Null gives an empty string.

    .EXAMPLE
        ConvertTo-MtWordText -Text 'Research & Development'

        Returns 'Research &amp; Development'.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Position = 0)]
        [AllowNull()]
        [object] $Text
    )

    if ($null -eq $Text) { return '' }
    $clean = [regex]::Replace([string]$Text, '[^\u0009\u000A\u000D -\uD7FF\uE000-\uFFFD]', '')
    return [System.Security.SecurityElement]::Escape($clean)
}

function Get-MtWordRun {
    <#
    .SYNOPSIS
        Returns the WordprocessingML for one run of text.

    .DESCRIPTION
        A run is a stretch of text with one formatting. Paragraphs, table cells and links are built from runs.

    .PARAMETER Text
        The text of the run.

    .PARAMETER Bold
        Makes the text bold.

    .PARAMETER Italic
        Makes the text italic.

    .PARAMETER Color
        Text colour as six hexadecimal digits, for example C62828.

    .PARAMETER Size
        Font size in half-points: 21 is 10.5 pt. Zero keeps the size of the paragraph style.

    .EXAMPLE
        Get-MtWordRun -Text 'Completed' -Bold

        Returns a bold run with the text Completed.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Position = 0)]
        [AllowEmptyString()]
        [string] $Text = '',

        [switch] $Bold,

        [switch] $Italic,

        [string] $Color = '',

        [int] $Size = 0
    )

    $properties = ''
    if ($Bold) { $properties += '<w:b/>' }
    if ($Italic) { $properties += '<w:i/>' }
    if ($Color -match '^[0-9A-Fa-f]{6}$') { $properties += "<w:color w:val=`"$Color`"/>" }
    if ($Size -gt 0) { $properties += "<w:sz w:val=`"$Size`"/><w:szCs w:val=`"$Size`"/>" }
    if ($properties) { $properties = "<w:rPr>$properties</w:rPr>" }
    return "<w:r>$properties<w:t xml:space=`"preserve`">$(ConvertTo-MtWordText $Text)</w:t></w:r>"
}

function Get-MtWordParagraph {
    <#
    .SYNOPSIS
        Returns the WordprocessingML for one paragraph.

    .DESCRIPTION
        Builds a paragraph from plain text or from runs that are already built, with an optional style,
        a bullet, centred alignment or a page break after it.

    .PARAMETER Text
        Plain text for a paragraph with one run. Ignored when Runs is given.

    .PARAMETER Runs
        Run XML from Get-MtWordRun or Get-MtWordLink.

    .PARAMETER Style
        The paragraph style: Title, Subtitle, Heading1, Heading2, Heading3 or Note.

    .PARAMETER Bullet
        Starts the paragraph with a bullet and indents it.

    .PARAMETER Center
        Centres the paragraph.

    .PARAMETER KeepNext
        Keeps the paragraph on the same page as the one after it.

    .PARAMETER PageBreak
        Returns a paragraph that only holds a page break.

    .EXAMPLE
        Get-MtWordParagraph -Text 'At a glance' -Style Heading1

        Returns a first-level heading.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Position = 0)]
        [AllowEmptyString()]
        [string] $Text = '',

        [string] $Runs = '',

        [ValidateSet('', 'Title', 'Subtitle', 'Heading1', 'Heading2', 'Heading3', 'Note')]
        [string] $Style = '',

        [switch] $Bullet,

        [switch] $Center,

        [switch] $KeepNext,

        [switch] $PageBreak
    )

    if ($PageBreak) { return '<w:p><w:r><w:br w:type="page"/></w:r></w:p>' }

    $properties = ''
    if ($Style) { $properties += "<w:pStyle w:val=`"$Style`"/>" }
    if ($KeepNext) { $properties += '<w:keepNext/>' }
    if ($Bullet) { $properties += '<w:spacing w:after="60"/><w:ind w:left="360" w:hanging="240"/>' }
    if ($Center) { $properties += '<w:jc w:val="center"/>' }
    if ($properties) { $properties = "<w:pPr>$properties</w:pPr>" }

    $body = if ($Runs) { $Runs } else { Get-MtWordRun -Text $Text }
    if ($Bullet) { $body = (Get-MtWordRun -Text ([string][char]0x2022 + ' ')) + $body }
    return "<w:p>$properties$body</w:p>"
}

function Get-MtWordTable {
    <#
    .SYNOPSIS
        Returns the WordprocessingML for a table.

    .DESCRIPTION
        Builds a table with a shaded header row that repeats on every page and rows that do not split across
        pages. A cell is given as paragraph XML; plain text is wrapped in a paragraph.

    .PARAMETER Header
        The column titles. Leave empty for a table without a header row.

    .PARAMETER Row
        The rows, each an array with one entry per column: paragraph XML, or plain text.

    .PARAMETER Width
        The width of each column in twentieths of a point (1440 is one inch).

    .PARAMETER HeaderFill
        Fill colour of the header row as six hexadecimal digits.

    .PARAMETER FirstColumnFill
        Fill colour for the first column, for a table that lists labels and values.

    .EXAMPLE
        Get-MtWordTable -Header 'Measure', 'Score' -Row @(, @('Your organization', '37%')) -Width 5000, 4360

        Returns a table with one row.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [string[]] $Header = @(),

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]] $Row,

        [Parameter(Mandatory)]
        [int[]] $Width,

        [string] $HeaderFill = '1F3864',

        [string] $FirstColumnFill = ''
    )

    $cell = {
        param([string] $Content, [int] $CellWidth, [string] $Fill)
        $shade = if ($Fill) { "<w:shd w:val=`"clear`" w:color=`"auto`" w:fill=`"$Fill`"/>" } else { '' }
        if (-not $Content) { $Content = '<w:p/>' }
        elseif ($Content -notmatch '^\s*<w:(p|tbl)[ >/]') { $Content = Get-MtWordParagraph -Runs (Get-MtWordRun -Text $Content -Size 19) }
        "<w:tc><w:tcPr><w:tcW w:w=`"$CellWidth`" w:type=`"dxa`"/>$shade</w:tcPr>$Content</w:tc>"
    }

    $border = 'w:val="single" w:sz="4" w:space="0" w:color="BFBFBF"'
    $borders = "<w:tblBorders><w:top $border/><w:left $border/><w:bottom $border/><w:right $border/><w:insideH $border/><w:insideV $border/></w:tblBorders>"
    $margins = '<w:tblCellMar><w:top w:w="60" w:type="dxa"/><w:left w:w="100" w:type="dxa"/><w:bottom w:w="60" w:type="dxa"/><w:right w:w="100" w:type="dxa"/></w:tblCellMar>'
    $grid = ($Width | ForEach-Object { "<w:gridCol w:w=`"$_`"/>" }) -join ''
    $total = ($Width | Measure-Object -Sum).Sum

    $xml = [System.Text.StringBuilder]::new()
    [void]$xml.Append("<w:tbl><w:tblPr><w:tblW w:w=`"$total`" w:type=`"dxa`"/>$borders<w:tblLayout w:type=`"fixed`"/>$margins</w:tblPr><w:tblGrid>$grid</w:tblGrid>")

    if ($Header.Count -gt 0) {
        $cells = for ($i = 0; $i -lt $Width.Count; $i++) {
            $title = if ($i -lt $Header.Count) { $Header[$i] } else { '' }
            & $cell (Get-MtWordParagraph -Runs (Get-MtWordRun -Text $title -Bold -Color 'FFFFFF' -Size 19)) $Width[$i] $HeaderFill
        }
        [void]$xml.Append("<w:tr><w:trPr><w:cantSplit/><w:tblHeader/></w:trPr>$($cells -join '')</w:tr>")
    }

    foreach ($entry in $Row) {
        $values = @($entry)
        $cells = for ($i = 0; $i -lt $Width.Count; $i++) {
            $value = if ($i -lt $values.Count) { [string]$values[$i] } else { '' }
            $fill = if ($i -eq 0) { $FirstColumnFill } else { '' }
            & $cell $value $Width[$i] $fill
        }
        [void]$xml.Append("<w:tr><w:trPr><w:cantSplit/></w:trPr>$($cells -join '')</w:tr>")
    }

    # Word needs a paragraph after a table.
    [void]$xml.Append('</w:tbl><w:p><w:pPr><w:spacing w:after="0"/></w:pPr></w:p>')
    return $xml.ToString()
}

function Export-MtWordDocument {
    <#
    .SYNOPSIS
        Writes a Word document (.docx) from WordprocessingML that is already built.

    .DESCRIPTION
        A .docx file is a ZIP package of XML parts. This writes those parts directly, so no installation of
        Word is needed and it works on Windows, Linux and macOS. The document gets the report's styles, a
        footer with the page number and, when an image is given, the image part the cover page refers to as
        rIdCover.

        An existing file at the path is replaced.

    .PARAMETER Path
        The file to write.

    .PARAMETER Body
        The content of the document body: paragraphs and tables.

    .PARAMETER Relationship
        The relationship elements of the hyperlinks in the body, as Get-MtWordLink collected them.

    .PARAMETER CoverImage
        The content of the cover picture, PNG or JPEG. Leave empty for a document without a picture.

    .PARAMETER CoverImageExtension
        png or jpeg, as Get-MtWordImageSize reports it.

    .PARAMETER AccentColor
        Colour of the title and the headings as six hexadecimal digits.

    .PARAMETER FooterText
        Text shown in the footer of every page, before the page number.

    .PARAMETER Landscape
        Writes the pages in landscape.

    .EXAMPLE
        Export-MtWordDocument -Path ./report.docx -Body (Get-MtWordParagraph -Text 'Hello') -Relationship $relationships

        Writes a document with one paragraph.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string] $Path,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string] $Body,

        [AllowEmptyCollection()]
        [System.Collections.Generic.List[string]] $Relationship = [System.Collections.Generic.List[string]]::new(),

        [byte[]] $CoverImage,

        [ValidateSet('', 'png', 'jpeg')]
        [string] $CoverImageExtension = '',

        [string] $AccentColor = '1F3864',

        [string] $FooterText = '',

        [switch] $Landscape
    )

    if ($AccentColor -notmatch '^[0-9A-Fa-f]{6}$') { $AccentColor = '1F3864' }
    $accent = $AccentColor.ToUpperInvariant()
    $hasImage = $CoverImage -and $CoverImage.Length -gt 0 -and $CoverImageExtension

    $w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
    $r = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
    $wp = 'http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing'
    $declaration = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'

    $pageSize = if ($Landscape) { '<w:pgSz w:w="15840" w:h="12240" w:orient="landscape"/>' } else { '<w:pgSz w:w="12240" w:h="15840"/>' }
    $section = "<w:sectPr><w:footerReference w:type=`"default`" r:id=`"rIdFooter`"/>$pageSize<w:pgMar w:top=`"1440`" w:right=`"1440`" w:bottom=`"1440`" w:left=`"1440`" w:header=`"720`" w:footer=`"720`" w:gutter=`"0`"/></w:sectPr>"
    $document = "$declaration<w:document xmlns:w=`"$w`" xmlns:r=`"$r`" xmlns:wp=`"$wp`"><w:body>$Body$section</w:body></w:document>"

    $footerRun = '<w:rPr><w:sz w:val="16"/><w:szCs w:val="16"/><w:color w:val="7F7F7F"/></w:rPr>'
    $footerLabel = if ($FooterText) { "$FooterText   |   Page " } else { 'Page ' }
    $footer = "$declaration<w:ftr xmlns:w=`"$w`" xmlns:r=`"$r`"><w:p><w:pPr><w:jc w:val=`"center`"/></w:pPr><w:r>$footerRun<w:t xml:space=`"preserve`">$(ConvertTo-MtWordText $footerLabel)</w:t></w:r><w:r>$footerRun<w:fldChar w:fldCharType=`"begin`"/></w:r><w:r>$footerRun<w:instrText xml:space=`"preserve`"> PAGE </w:instrText></w:r><w:r>$footerRun<w:fldChar w:fldCharType=`"separate`"/></w:r><w:r>$footerRun<w:t>1</w:t></w:r><w:r>$footerRun<w:fldChar w:fldCharType=`"end`"/></w:r></w:p></w:ftr>"

    $font = '<w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial" w:eastAsia="Arial"/>'
    $styles = @"
$declaration
<w:styles xmlns:w="$w">
<w:docDefaults><w:rPrDefault><w:rPr>$font<w:sz w:val="21"/><w:szCs w:val="21"/><w:lang w:val="en-US"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="264" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>
<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>
<w:style w:type="character" w:default="1" w:styleId="DefaultParagraphFont"><w:name w:val="Default Paragraph Font"/><w:uiPriority w:val="1"/><w:semiHidden/></w:style>
<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="240" w:after="120"/></w:pPr><w:rPr>$font<w:b/><w:sz w:val="52"/><w:szCs w:val="52"/><w:color w:val="$accent"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Subtitle"><w:name w:val="Subtitle"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:rPr>$font<w:sz w:val="28"/><w:szCs w:val="28"/><w:color w:val="404040"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="320" w:after="140"/><w:outlineLvl w:val="0"/></w:pPr><w:rPr>$font<w:b/><w:sz w:val="32"/><w:szCs w:val="32"/><w:color w:val="$accent"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="240" w:after="100"/><w:outlineLvl w:val="1"/></w:pPr><w:rPr>$font<w:b/><w:sz w:val="25"/><w:szCs w:val="25"/><w:color w:val="$accent"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading3"><w:name w:val="heading 3"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/><w:pPr><w:keepNext/><w:spacing w:before="200" w:after="80"/><w:outlineLvl w:val="2"/></w:pPr><w:rPr>$font<w:b/><w:sz w:val="22"/><w:szCs w:val="22"/><w:color w:val="262626"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Note"><w:name w:val="Note"/><w:basedOn w:val="Normal"/><w:qFormat/><w:rPr><w:i/><w:sz w:val="18"/><w:szCs w:val="18"/><w:color w:val="595959"/></w:rPr></w:style>
<w:style w:type="character" w:styleId="Hyperlink"><w:name w:val="Hyperlink"/><w:basedOn w:val="DefaultParagraphFont"/><w:uiPriority w:val="99"/><w:unhideWhenUsed/><w:rPr><w:color w:val="0563C1"/><w:u w:val="single"/></w:rPr></w:style>
</w:styles>
"@

    $coverRelationship = if ($hasImage) { "<Relationship Id=`"rIdCover`" Type=`"$r/image`" Target=`"media/cover.$CoverImageExtension`"/>" } else { '' }
    $documentRelationships = "$declaration<Relationships xmlns=`"http://schemas.openxmlformats.org/package/2006/relationships`"><Relationship Id=`"rIdStyles`" Type=`"$r/styles`" Target=`"styles.xml`"/><Relationship Id=`"rIdFooter`" Type=`"$r/footer`" Target=`"footer1.xml`"/>$coverRelationship$($Relationship -join '')</Relationships>"
    $contentTypes = "$declaration<Types xmlns=`"http://schemas.openxmlformats.org/package/2006/content-types`"><Default Extension=`"rels`" ContentType=`"application/vnd.openxmlformats-package.relationships+xml`"/><Default Extension=`"xml`" ContentType=`"application/xml`"/><Default Extension=`"png`" ContentType=`"image/png`"/><Default Extension=`"jpeg`" ContentType=`"image/jpeg`"/><Override PartName=`"/word/document.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml`"/><Override PartName=`"/word/styles.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml`"/><Override PartName=`"/word/footer1.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml`"/></Types>"
    $rootRelationships = "$declaration<Relationships xmlns=`"http://schemas.openxmlformats.org/package/2006/relationships`"><Relationship Id=`"rId1`" Type=`"$r/officeDocument`" Target=`"word/document.xml`"/></Relationships>"

    $utf8 = [System.Text.UTF8Encoding]::new($false)
    $parts = [ordered]@{
        '[Content_Types].xml'          = $utf8.GetBytes($contentTypes)
        '_rels/.rels'                  = $utf8.GetBytes($rootRelationships)
        'word/document.xml'            = $utf8.GetBytes($document)
        'word/styles.xml'              = $utf8.GetBytes($styles)
        'word/footer1.xml'             = $utf8.GetBytes($footer)
        'word/_rels/document.xml.rels' = $utf8.GetBytes($documentRelationships)
    }
    if ($hasImage) { $parts["word/media/cover.$CoverImageExtension"] = $CoverImage }

    $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
    $folder = Split-Path -Path $fullPath -Parent
    if ($folder -and -not (Test-Path -LiteralPath $folder)) { New-Item -Path $folder -ItemType Directory -Force | Out-Null }
    if (Test-Path -LiteralPath $fullPath) { Remove-Item -LiteralPath $fullPath -Force }

    # Windows PowerShell 5.1 does not load the compression assembly on its own.
    Add-Type -AssemblyName System.IO.Compression -ErrorAction SilentlyContinue

    $stream = [System.IO.File]::Open($fullPath, [System.IO.FileMode]::CreateNew)
    try {
        $zip = [System.IO.Compression.ZipArchive]::new($stream, [System.IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($name in $parts.Keys) {
                $entry = $zip.CreateEntry($name)
                $entryStream = $entry.Open()
                try {
                    $bytes = [byte[]]$parts[$name]
                    $entryStream.Write($bytes, 0, $bytes.Length)
                } finally {
                    $entryStream.Dispose()
                }
            }
        } finally {
            $zip.Dispose()
        }
    } finally {
        $stream.Dispose()
    }

    return $fullPath
}
