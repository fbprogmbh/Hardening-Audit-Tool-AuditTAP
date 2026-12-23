<#
BSD 3-Clause License
Copyright (c) 2023, FB Pro GmbH
All rights reserved.
Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:
* Redistributions of source code must retain the above copyright notice, this
  list of conditions and the following disclaimer.
* Redistributions in binary form must reproduce the above copyright notice,
  this list of conditions and the following disclaimer in the documentation
  and/or other materials provided with the distribution.
* Neither the name of the copyright holder nor the names of its
  contributors may be used to endorse or promote products derived from
  this software without specific prior written permission.
THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
#>

# Fills in the HTML template from the template folder

enum AuditInfoStatus {
	True
	False
	Warning
	None
	Error
}

$ScriptRoot = Split-Path -Parent $PSCommandPath
$TemplateRoot = Join-Path $ScriptRoot 'template'

$Settings = Import-PowerShellDataFile -Path (Join-Path $ScriptRoot 'Settings.psd1')
$ModuleVersion = (Import-PowerShellDataFile -Path (Join-Path $ScriptRoot 'ATAPHtmlReport.psd1')).ModuleVersion

$global:CISToAttackMappingData = Get-Content -Raw (Join-Path $ScriptRoot 'resources\CISToAttackMappingData.json') | ConvertFrom-Json

# CSS class for AuditinfoStatus
$StatusBadgeClass = @{
	True    = 'bg-passed'
	False   = 'bg-failed'
	Warning = 'bg-warning'
}

# Labels for status
function Get-StatusLabel {
	param([string] $Status)

	switch ($Status) {
		'True' { return 'Passed' }
		'False' { return 'Failed' }
		'Warning' { return 'Warning' }
		'Error' { return 'Error' }
		default { return 'N/A' }
	}
}

function Get-StatusBadgeClass {
	param([string] $Status)
	if ($StatusBadgeClass.ContainsKey($Status)) {
		return $StatusBadgeClass[$Status]
	}
	return 'bg-unknown'
}

# The based on entry for a benchmark section with the date removed
function Get-BasedOnForSection {
	param([string] $SectionTitle, [string[]] $BasedOn)

	if (-not $BasedOn -or -not $SectionTitle) { return '' }

	if ($SectionTitle -match 'BSI') {
		# BSI has two source documents logging and SiSYPHus come from telemetry while the rest come from hardening
		$needle = if ($SectionTitle -match 'Logging|SiSyPHus-BSI') { 'Telemetry' } else { 'Configuration Recommendations' }
		$matched = @($BasedOn | Where-Object { $_ -like '*BSI*' -and $_ -like "*$needle*" })
	}
	else {
		$keyword = ($SectionTitle -split '\s+')[0]
		$matched = @($BasedOn | Where-Object { $_ -like "$keyword*" })
	}

	if ($matched.Count -eq 0) { return '' }

	$cleaned = foreach ($entry in $matched) {
		# Keep the benchmark version but remove the date
		$text = ($entry -replace '\s*[,:]?\s*Date:?\s*[\d./-]+', '').Trim()
		# Remove the repeated benchmark name from the start
		if ($text.StartsWith($SectionTitle, [StringComparison]::OrdinalIgnoreCase)) {
			$text = $text.Substring($SectionTitle.Length).Trim()
		}
		$text
	}
	return ($cleaned -join ' | ')
}

# A failure wins over warning and error which win over pass otherwise no data
function Join-ATAPReportStatus {
	param([string[]] $Statuses)

	if ($Statuses -contains 'False') { return 'False' }
	if ($Statuses -contains 'Error') { return 'Warning' }
	if ($Statuses -contains 'Warning') { return 'Warning' }
	if ($Statuses -contains 'True') { return 'True' }
	return 'None'
}

# Turns a section and its subsections into one flat list of audits
function Select-ConfigAudit {
	param(
		[Parameter(ValueFromPipelineByPropertyName = $true)]
		[Alias('AuditInfos')]
		[array] $ConfigAudits,

		[Parameter(ValueFromPipelineByPropertyName = $true)]
		[array] $Subsections
	)

	process {
		$results = @()
		if ($ConfigAudits) { $results += $ConfigAudits }
		foreach ($subsection in $Subsections) {
			$results += $subsection | Select-ConfigAudit
		}
		return $results
	}
}

# Template has {{NAME}} fields and html comment blocks for repeat and if while the model is a hashtable

function ConvertTo-HtmlText {
	param([string] $Text)

	if ($null -eq $Text) { return '' }
	return $Text.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;').Replace("'", '&#39;')
}

function Expand-TemplateFields {
	param(
		[string] $Html,
		[hashtable] $Fields
	)

	$evaluator = {
		param($match)
		$name = $match.Groups[1].Value
		$value = $Fields[$name]
		if ($null -eq $value) { $value = '' }
		if ($name.EndsWith('_HTML')) { return [string]$value }
		return ConvertTo-HtmlText ([string]$value)
	}

	return [regex]::Replace($Html, '\{\{([A-Z0-9_]+)\}\}', $evaluator)
}

function Expand-TemplateBlocks {
	param(
		[string] $Html,
		[hashtable] $Model
	)

	$repeatEvaluator = {
		param($match)
		$name = $match.Groups[1].Value
		$rowTemplate = $match.Groups[2].Value
		$rows = $Model[$name]
		if (-not $rows) { return '' }

		$builder = [System.Text.StringBuilder]::new()
		foreach ($row in $rows) {
			[void]$builder.Append((Expand-TemplateFields -Html $rowTemplate -Fields $row))
		}
		return $builder.ToString()
	}
	$Html = [regex]::Replace($Html, '(?s)<!--#REPEAT:([A-Z0-9_]+)-->(.*?)<!--#END:\1-->', $repeatEvaluator)

	$ifEvaluator = {
		param($match)
		$name = $match.Groups[1].Value
		if ($Model[$name]) { return $match.Groups[2].Value }
		return ''
	}
	$Html = [regex]::Replace($Html, '(?s)<!--#IF:([A-Z0-9_]+)-->(.*?)<!--#END:\1-->', $ifEvaluator)

	return $Html
}

function Invoke-ReportTemplate {
	param(
		[string] $Html,
		[hashtable] $Model
	)

	$Html = Expand-TemplateBlocks -Html $Html -Model $Model
	$Html = Expand-TemplateFields -Html $Html -Fields $Model

	$leftovers = [regex]::Matches($Html, '\{\{[A-Z0-9_]+\}\}|<!--#(?:REPEAT|IF|END):[A-Z0-9_]+-->')
	if ($leftovers.Count -gt 0) {
		$names = ($leftovers | ForEach-Object { $_.Value } | Select-Object -Unique) -join ', '
		Write-Warning "ATAPHtmlReport: report was written with unresolved placeholders: $names"
	}

	return $Html
}

# Inlines styles and scripts and images so the report is one file
function ConvertTo-SingleFileHtml {
	param(
		[string] $Html
	)

	$Html = [regex]::Replace($Html, '<link[^>]*href="styles/([^"]+)"[^>]*>', {
			param($match)
			$file = Join-Path (Join-Path $TemplateRoot 'styles') $match.Groups[1].Value
			if (Test-Path $file) {
				return "<style>`n$(Get-Content $file -Raw)`n</style>"
			}
			return ''
		})

	$Html = [regex]::Replace($Html, '<script[^>]*src="scripts/([^"]+)"[^>]*>\s*</script>', {
			param($match)
			$file = Join-Path (Join-Path $TemplateRoot 'scripts') $match.Groups[1].Value
			if (Test-Path $file) {
				return "<script>`n$(Get-Content $file -Raw)`n</script>"
			}
			return ''
		})

	$Html = [regex]::Replace($Html, 'src="img/([^"]+)"', {
			param($match)
			$file = Join-Path (Join-Path $TemplateRoot 'img') $match.Groups[1].Value
			if (-not (Test-Path $file)) { return $match.Value }

			$extension = [IO.Path]::GetExtension($file).ToLowerInvariant()
			$mimeType = switch ($extension) {
				'.png' { 'image/png' }
				'.jpg' { 'image/jpeg' }
				'.jpeg' { 'image/jpeg' }
				'.svg' { 'image/svg+xml' }
				'.webp' { 'image/webp' }
				default { 'application/octet-stream' }
			}
			$base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($file))
			return "src=`"data:$mimeType;base64,$base64`""
		})

	return $Html
}

# Building the data the template needs

function Get-StatusCounts {
	param([string[]] $Statuses)

	$counts = [ordered]@{
		passed  = ($Statuses | Where-Object { $_ -eq 'True' }).Count
		failed  = ($Statuses | Where-Object { $_ -eq 'False' }).Count
		warning = ($Statuses | Where-Object { $_ -eq 'Warning' }).Count
	}
	$counts.unknown = $Statuses.Count - $counts.passed - $counts.failed - $counts.warning
	return $counts
}

function Get-StatusPercentages {
	param([hashtable] $Counts, [int] $Total)

	$percentages = @{}
	foreach ($key in $Counts.Keys) {
		if ($Total -gt 0) {
			$percentages[$key] = [math]::Round(100 * $Counts[$key] / $Total, 2)
		}
		else {
			$percentages[$key] = 0
		}
	}
	return $percentages
}

# Reads a dotted path value from the system information object
function Get-InfoValue {
	param($Object, [string] $Property)

	$value = $Object
	foreach ($part in $Property.Split('.')) {
		if ($null -eq $value) { return 'n/a' }
		$prop = $value.PSObject.Properties[$part]
		if ($null -eq $prop) { return 'n/a' }
		$value = $prop.Value
	}

	if ($null -eq $value -or "$value" -eq '') { return 'n/a' }
	return [string]$value
}

# Risk dot position and level using the old logic
function Get-RiskMatrixPosition {
	param([double] $PassedPercent, $RSReport)

	$failedSeverityRules = 0
	if ($RSReport) {
		$failedSeverityRules = @($RSReport.RSSeverityReport.AuditInfos | Where-Object { $_.Status -eq 'False' }).Count
	}

	if ($PassedPercent -gt 80) { $quantityValue = 1 }
	elseif ($PassedPercent -gt 65) { $quantityValue = 2 }
	elseif ($PassedPercent -gt 50) { $quantityValue = 3 }
	else { $quantityValue = 4 }

	$severityValue = if ($failedSeverityRules -eq 0) { 1 } else { 4 }

	$levels = @{ 1 = 'Low'; 2 = 'Medium'; 3 = 'High'; 4 = 'Critical' }
	$overall = [math]::Max($quantityValue, $severityValue)

	# The matrix is 3 by 3 so the dot snaps to a cell centre
	# The four quantity levels share three columns
	$column = [math]::Min($quantityValue, 3)
	$row = if ($severityValue -eq 1) { 3 } else { 1 }

	return @{
		Level = $levels[$overall]
		Left  = [math]::Round((($column - 0.5) / 3) * 100, 1)
		Top   = [math]::Round((($row - 0.5) / 3) * 100, 1)
	}
}

function Get-ATAPHtmlReport {
	<#
	.Synopsis
		Generates an audit report as an html file
	.Description
		Reads the audit data and writes it into an html report
	.Parameter Path
		Relative path of the file to write
	.Example
		Get-ATAPHtmlReport -Path "MyReport.html"
	#>

	[CmdletBinding()]
	[OutputType([string])]
	param(
		[Parameter(Mandatory = $true)]
		[string] $Path,

		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
		[string] $Title,

		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
		[string] $AuditorVersion,

		[Parameter(Mandatory = $true, ValueFromPipelineByPropertyName = $true)]
		[string[]] $BasedOn,

		[Parameter(ValueFromPipelineByPropertyName = $true)]
		[array] $Sections,

		[Parameter(ValueFromPipelineByPropertyName = $true)]
		[RSFullReport[]] $RSReport,

		[Parameter(ValueFromPipelineByPropertyName = $true)]
		[FoundationReport] $FoundationReport,

		[switch] $RiskScore,

		[Parameter(ValueFromPipelineByPropertyName = $true)]
		[hashtable] $hashtable_sha256,

		[Parameter(ValueFromPipelineByPropertyName = $true)]
		[SystemInformation] $SystemInformation
	)

	process {
		Write-Progress -Activity 'Creating HTML report' -Status 'Collecting audit results' -PercentComplete 10
		$allAudits = @(foreach ($section in $Sections) { $section | Select-ConfigAudit })
		$overallCounts = Get-StatusCounts -Statuses $allAudits.Status
		$overallPercentages = Get-StatusPercentages -Counts $overallCounts -Total $allAudits.Count
		Write-Progress -Activity 'Creating HTML report' -Status 'Building per-section summaries' -PercentComplete 30
		$subBenchmarks = @(foreach ($section in $Sections) {
			$sectionAudits = @($section | Select-ConfigAudit)
			$sectionCounts = Get-StatusCounts -Statuses $sectionAudits.Status
			$sectionPercentages = Get-StatusPercentages -Counts $sectionCounts -Total $sectionAudits.Count
			$sectionHash = ''
			if ($hashtable_sha256 -and $hashtable_sha256.ContainsKey($section.Title)) {
				$sectionHash = [string]$hashtable_sha256[$section.Title]
			}
			$sectionHashShort = $sectionHash
			if ($sectionHashShort.Length -gt 8) { $sectionHashShort = $sectionHashShort.Substring(0, 8) }
			@{
				ENTRY_SUBBENCHMARK_NAME               = $section.Title
				ENTRY_SUBBENCHMARK_HASH               = $sectionHash
				ENTRY_SUBBENCHMARK_HASH_SHORT         = $sectionHashShort
				ENTRY_SUBBENCHMARK_SOURCE             = Get-BasedOnForSection -SectionTitle $section.Title -BasedOn $BasedOn
				ENTRY_SUBBENCHMARK_PASSED             = $sectionCounts.passed
				ENTRY_SUBBENCHMARK_FAILED             = $sectionCounts.failed
				ENTRY_SUBBENCHMARK_WARNING            = $sectionCounts.warning
				ENTRY_SUBBENCHMARK_UNKNOWN            = $sectionCounts.unknown
				ENTRY_SUBBENCHMARK_PASSED_PERCENTAGE  = $sectionPercentages.passed
				ENTRY_SUBBENCHMARK_FAILED_PERCENTAGE  = $sectionPercentages.failed
				ENTRY_SUBBENCHMARK_WARNING_PERCENTAGE = $sectionPercentages.warning
				ENTRY_SUBBENCHMARK_UNKNOWN_PERCENTAGE = $sectionPercentages.unknown
				ENTRY_SUBBENCHMARK_PASSED_WIDTH       = $sectionPercentages.passed
				ENTRY_SUBBENCHMARK_FAILED_WIDTH       = $sectionPercentages.failed
				ENTRY_SUBBENCHMARK_WARNING_WIDTH      = $sectionPercentages.warning
				ENTRY_SUBBENCHMARK_UNKNOWN_WIDTH      = $sectionPercentages.unknown
			}
		})
		Write-Progress -Activity 'Creating HTML report' -Status 'Building the details table' -PercentComplete 55
		$detailRows = @(foreach ($section in $Sections) {
			$benchmarkTitle = $section.Title
			if ($section.AuditInfos) {
				foreach ($audit in @($section.AuditInfos)) {
					@{
						ENTRY_DETAIL_ID           = $audit.Id
						ENTRY_DETAIL_BENCHMARK    = $benchmarkTitle
						ENTRY_DETAIL_CATEGORY     = $benchmarkTitle
						ENTRY_DETAIL_TASK         = $audit.Task
						ENTRY_DETAIL_MESSAGE      = $audit.Message
						ENTRY_DETAIL_STATUS       = Get-StatusLabel $audit.Status
						ENTRY_DETAIL_STATUS_CLASS = Get-StatusBadgeClass $audit.Status
					}
				}
			}
			foreach ($subsection in @($section.Subsections)) {
				if ($null -eq $subsection -or -not $subsection.AuditInfos) { continue }
				$categoryTitle = $subsection.Title
				foreach ($audit in @($subsection.AuditInfos)) {
					@{
						ENTRY_DETAIL_ID           = $audit.Id
						ENTRY_DETAIL_BENCHMARK    = $benchmarkTitle
						ENTRY_DETAIL_CATEGORY     = $categoryTitle
						ENTRY_DETAIL_TASK         = $audit.Task
						ENTRY_DETAIL_MESSAGE      = $audit.Message
						ENTRY_DETAIL_STATUS       = Get-StatusLabel $audit.Status
						ENTRY_DETAIL_STATUS_CLASS = Get-StatusBadgeClass $audit.Status
					}
				}
			}
		})
		# Severity rules feed the risk score and the old code labels them all critical
		$severityRules = @()
		if ($RSReport) {
			$severityRules = @($RSReport | ForEach-Object { $_.RSSeverityReport.AuditInfos } | Where-Object { $null -ne $_ })
		}
		$severityRows = @(foreach ($rule in $severityRules) {
			@{
				ENTRY_SEVERITY_ID           = $rule.Id
				ENTRY_SEVERITY_TASK         = $rule.Task
				ENTRY_SEVERITY_STATUS       = Get-StatusLabel $rule.Status
				ENTRY_SEVERITY_STATUS_CLASS = Get-StatusBadgeClass $rule.Status
				ENTRY_SEVERITY_LEVEL        = 'Critical'
			}
		})
		# Base data has summary rows and one detail row per check
		$foundationSections = @()
		if ($FoundationReport) {
			$foundationSections = @($FoundationReport.Sections | Where-Object { $null -ne $_ })
		}
		$foundationSectionRows = @(foreach ($foundationSection in $foundationSections) {
			$foundationAudits = @($foundationSection | Select-ConfigAudit)
			$foundationCounts = Get-StatusCounts -Statuses $foundationAudits.Status
			@{
				ENTRY_FS_NAME   = $foundationSection.Title
				ENTRY_FS_PASSED = $foundationCounts.passed
				ENTRY_FS_FAILED = $foundationCounts.failed
			}
		})
		$foundationRows = @(foreach ($foundationSection in $foundationSections) {
			# The base data areas are subsections and the parent only groups them
			$foundationGroups = @($foundationSection) + @($foundationSection.SubSections | Where-Object { $null -ne $_ })
			foreach ($foundationGroup in $foundationGroups) {
				foreach ($audit in @($foundationGroup.AuditInfos)) {
					# The parent section can hold one empty placeholder audit which is not a check
					if (-not $audit.Id -and -not $audit.Task) { continue }
					@{
						ENTRY_FOUNDATION_ID           = $audit.Id
						ENTRY_FOUNDATION_CATEGORY     = $foundationGroup.Title
						ENTRY_FOUNDATION_TASK         = $audit.Task
						ENTRY_FOUNDATION_STATUS       = Get-StatusLabel $audit.Status
						ENTRY_FOUNDATION_STATUS_CLASS = Get-StatusBadgeClass $audit.Status
					}
				}
			}
		})
		Write-Progress -Activity 'Creating HTML report' -Status 'Filling in the template' -PercentComplete 80
		$systemStatus = Join-ATAPReportStatus -Statuses $allAudits.Status
		$riskAssessment = Get-RiskMatrixPosition -PassedPercent $overallPercentages.passed -RSReport $RSReport
		$riskClass = 'critical'
		if ($riskAssessment.Level -eq 'Low') { $riskClass = 'low' }
		$bodyClass = 'no-risk'
		if ($RiskScore) { $bodyClass = 'with-risk' }
		$model = @{
			BODY_CLASS      = $bodyClass
			RISK_SCORE      = [bool]$RiskScore
			TITLE           = $Title
			REPORT_HASH 	= [string]$hashtable_sha256[$Title]
			SOLUTIONS_LINK  = $Settings.SolutionsLink
			GENERATED_ON    = (Get-Date).ToString('yyyy-MM-dd HH:mm')
			AUDITOR_VERSION = $AuditorVersion
			SYSTEM_STATUS   = $systemStatus
			RISK_LEVEL      = $riskAssessment.Level
			RISK_CLASS      = $riskClass
			# Extra class so the alert icon only shows for high and critical
			RISK_ALERT_CLASS = if ($riskAssessment.Level -in @('High', 'Critical')) { 'has-alert' } else { '' }
			TESTS_FAILED    = $overallCounts.failed
			TESTS_TOTAL     = $allAudits.Count
			MATRIX_DOT_TOP  = $riskAssessment.Top
			MATRIX_DOT_LEFT = $riskAssessment.Left
			OVERALL_PASSED              = $overallCounts.passed
			OVERALL_FAILED              = $overallCounts.failed
			OVERALL_WARNING             = $overallCounts.warning
			OVERALL_UNKNOWN             = $overallCounts.unknown
			OVERALL_PASSED_PERCENTAGE   = $overallPercentages.passed
			OVERALL_FAILED_PERCENTAGE   = $overallPercentages.failed
			OVERALL_WARNING_PERCENTAGE  = $overallPercentages.warning
			OVERALL_UNKNOWN_PERCENTAGE  = $overallPercentages.unknown
			OVERALL_PASSED_WIDTH        = $overallPercentages.passed
			OVERALL_FAILED_WIDTH        = $overallPercentages.failed
			OVERALL_WARNING_WIDTH       = $overallPercentages.warning
			OVERALL_UNKNOWN_WIDTH       = $overallPercentages.unknown
			HOST_NAME             = Get-InfoValue $SystemInformation 'SoftwareInformation.Hostname'
			UPTIME                = Get-InfoValue $SystemInformation 'SoftwareInformation.SystemUptime'
			OPERATING_SYSTEM      = Get-InfoValue $SystemInformation 'SoftwareInformation.OperatingSystem'
			OS_BUILD_NUMBER       = Get-InfoValue $SystemInformation 'SoftwareInformation.BuildNumber'
			INSTALLATION_LANGUAGE = Get-InfoValue $SystemInformation 'SoftwareInformation.InstallationLanguage'
			LICENSE_STATUS        = Get-InfoValue $SystemInformation 'SoftwareInformation.LicenseStatus'
			DOMAIN_ROLE           = Get-InfoValue $SystemInformation 'SoftwareInformation.DomainRole'
			SYSTEM_MANUFACTURER   = Get-InfoValue $SystemInformation 'HardwareInformation.SystemManufacturer'
			SYSTEM_SKU            = Get-InfoValue $SystemInformation 'HardwareInformation.SystemSKU'
			SYSTEM_MODEL          = Get-InfoValue $SystemInformation 'HardwareInformation.SystemModel'
			SERIAL_NUMBER         = Get-InfoValue $SystemInformation 'HardwareInformation.SystemSerialnumber'
			BIOS_VERSION          = Get-InfoValue $SystemInformation 'HardwareInformation.BiosVersion'
			FREE_SPACE            = Get-InfoValue $SystemInformation 'HardwareInformation.FreeDiskSpace'
			FREE_RAM              = Get-InfoValue $SystemInformation 'HardwareInformation.FreePhysicalMemory'
			FOUNDATION_SECTION = $foundationSectionRows
			SEVERITY_ROW       = $severityRows
			FOUNDATION_ROW     = $foundationRows
			SUBBENCHMARK       = $subBenchmarks
			DETAIL_ROW         = $detailRows
		}
		$templateHtml = Get-Content (Join-Path $TemplateRoot 'index.html') -Raw -Encoding UTF8
		$reportHtml = Invoke-ReportTemplate -Html $templateHtml -Model $model

		# Strip the template indentation which is about 40 percent of a full report
		$reportHtml = [regex]::Replace($reportHtml, '>\s+<', '><')

		$reportHtml = ConvertTo-SingleFileHtml -Html $reportHtml
		#Fix for the script crashing when filename is empty
		if ([string]::IsNullOrWhiteSpace($Path)) {
    		$fileName = $ReportTitle -replace '[^\p{L}\p{N}._-]', '_'
    		$Path = Join-Path (Get-Location).Path "$fileName.html"
		}
		#If filename is still empty, use a generic one
		if ([string]::IsNullOrWhiteSpace($Path)) {
    		$Path = Join-Path (Get-Location).Path 'AuditTAP-Report.html'
		}

		# create file name incase Path variable does not contain it
		if (-not ($Path -match ".html")) {
			$fileName = $Title -replace '[^\p{L}\p{N}._-]', '_'
			$Path = Join-Path -Path $Path -ChildPath "$($fileName)_$(Get-Date -UFormat %Y%m%d_%H%M%S).html"
		}

		$outputDirectory = Split-Path -Parent $Path
		if ($outputDirectory -and -not (Test-Path $outputDirectory)) {
			New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
		}
		Set-Content -Path $Path -Value $reportHtml -Encoding utf8
		Write-Progress -Activity 'Creating HTML report' -Completed
		return $Path
	}
}
