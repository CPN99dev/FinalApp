param([string]$In, [string]$Out, [string]$Pdf)
# Mở báo cáo bằng Word, cập nhật mục lục, lưu .docx và xuất PDF để kiểm tra.
$job = Start-Job -ArgumentList $In, $Out, $Pdf {
  param($In, $Out, $Pdf)
  $w = New-Object -ComObject Word.Application
  $w.DisplayAlerts = 0
  try {
    $d = $w.Documents.Open($In, $false, $false, $false)
    foreach ($t in $d.TablesOfContents) { $t.Update() | Out-Null }
    $d.SaveAs2($Out, 16)
    $d.ExportAsFixedFormat($Pdf, 17, $false, 0)
    "pages " + $d.ComputeStatistics(2)
    $d.Close(0)
  } finally { $w.Quit() }
}
if (-not (Wait-Job $job -Timeout 240)) { Stop-Job $job; "TIMEOUT" }
Receive-Job $job
