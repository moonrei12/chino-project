Add-Type -AssemblyName System.Drawing
$ink='102944'
function New-Ink([string]$h){return [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#'+$h))}
function Draw-Fill($c,$x,$y,$w,$hh){$g.FillRectangle((New-Ink $c),[float]$x,[float]$y,[float]$w,[float]$hh)}
function Draw-Circle($c,$x,$y,$d){$g.FillEllipse((New-Ink $c),[float]$x,[float]$y,[float]$d,[float]$d)}
function Draw-Coast($c,$coords){
 $points=[Drawing.PointF[]]@(for($k=0;$k -lt $coords.Count;$k+=2){[Drawing.PointF]::new($coords[$k],$coords[$k+1])})
 $g.FillPolygon((New-Ink $c),$points)
}
function Draw-Title($s,$x,$y,$size,$col,$type='Arial',$style='Bold'){
 $font=[Drawing.Font]::new($type,$size,[Drawing.FontStyle]$style,[Drawing.GraphicsUnit]::Pixel)
 $g.DrawString($s,$font,(New-Ink $col),[float]$x,[float]$y,[Drawing.StringFormat]::GenericTypographic)
}
foreach ($i in @(0,1)){
 $W=if($i -eq 0){2340}else{1680}
 $im=[Drawing.Bitmap]::new($W,196)
 $g=[Drawing.Graphics]::FromImage($im);$g.SmoothingMode='AntiAlias';$g.TextRenderingHint='AntiAliasGridFit'
 Draw-Fill $ink 0 0 $W 196
 $g.TranslateTransform(($W-810),0)
 Draw-Fill '75c9ca' 0 0 810 196
 Draw-Circle 'ffe29d' 363 7 175
 Draw-Circle 'ff915f' 379 23 143
 Draw-Fill '1d91a2' 0 115 810 82
 Draw-Coast '087088' @(0,123,238,140,405,136,369,142,547,145,673,127,810,137,810,196,0,196)
 Draw-Coast 'ffe9ac' @(391,115,510,115,453,119,508,122,367,128,478,122,416,121)
 Draw-Coast 'f5e7c9' @(565,97,649,65,737,26,810,20,810,170,688,154,665,132,569,127)
 Draw-Coast 'b5c8b9' @(609,91,658,73,674,141,639,132,634,108,627,129,617,128)
 Draw-Coast '29796e' @(548,98,716,18,810,0,810,31,681,54,617,91)
 Draw-Coast $ink @(0,0,41,0,158,75,254,112,211,118,345,166,295,173,461,196,0,196)
 Draw-Coast 'f9d181' @(54,0,80,0,155,58,256,106,284,115,269,118,122,50)
 Draw-Coast $ink @(558,196,665,156,738,131,810,93,810,196)
 Draw-Coast 'fff2d3' @(247,99,261,29,277,29,289,110)
 Draw-Coast 'f45842' @(255,62,258,46,280,46,282,62)
 Draw-Fill $ink 253 27 32 7
 Draw-Fill $ink 258 14 21 13
 Draw-Fill 'fff4bb' 262 17 12 10
 Draw-Coast $ink @(250,15,269,3,286,15)
 foreach($a in @(316,526,553)){
 $b=21+($a%27)
 Draw-Coast $ink @($a,$b,($a+14),($b+4),($a+28),($b-2),($a+14),($b+10))
 }
 for($j=0;$j -lt 5;$j++){Draw-Fill '93d8cd' (348+$j*30) (150+$j*8) (102-$j*7) 2}
 $g.ResetTransform()
 Draw-Circle 'ff8654' 52 43 111
 for($j=0;$j -lt 4;$j++){Draw-Fill $ink 46 (100+14*$j) 120 6}
 Draw-Title 'TIDEWAY' 180 47 68 'fff0d5'
 Draw-Title 'C O A S T A L   R A I L' 186 121 22 '87d7d2'
 Draw-Fill '547787' 529 29 3 138
 if ($i -eq 0){
 Draw-Title 'The coast is calling.' 587 22 104 'fff0d5' 'Georgia' 'Italic'
 Draw-Title 'L O N D O N    /    B R I G H T O N      •      D A Y   R E T U R N S' 597 149 19 'ffb27d'
 }else{Draw-Title 'To the sea.' 563 48 65 'fff0d5' 'Georgia' 'Italic'}
 $im.Save((Join-Path $PSScriptRoot "Tideway$i.png"),[Drawing.Imaging.ImageFormat]::Png)
 $g.Dispose();$im.Dispose()
}
