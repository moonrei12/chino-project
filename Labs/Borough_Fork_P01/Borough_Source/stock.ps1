# Original artwork. Run powershell -File Borough_Source/stock.ps1
$ErrorActionPreference="Stop"
Add-Type -AssemblyName System.Drawing
$bmp=[Drawing.Bitmap]::new(2048,2048)
$g=[Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode="AntiAlias"
$g.TextRenderingHint="AntiAliasGridFit"
$r=[Random]::new(912)
$fmt=[Drawing.StringFormat]::new()
$fmt.Alignment="Center"
$fmt.LineAlignment="Center"
function Ink($c){[Drawing.ColorTranslator]::FromHtml("#"+$c)}
function Rect($c,$x,$y,$w,$h){
 $brush=[Drawing.SolidBrush]::new((Ink $c))
 $g.FillRectangle($brush,[single]$x,[single]$y,[single]$w,[single]$h)
 $brush.Dispose()
}
function Outline($c,$x,$y,$w,$h,$t=4){
 $pen=[Drawing.Pen]::new((Ink $c),$t)
 $g.DrawRectangle($pen,[single]$x,[single]$y,[single]$w,[single]$h)
 $pen.Dispose()
}
function Seal($c,$x,$y,$w,$h){
 $brush=[Drawing.SolidBrush]::new((Ink $c))
 $g.FillEllipse($brush,[single]$x,[single]$y,[single]$w,[single]$h)
 $brush.Dispose()
}
function TitleLine($s,$y,$size,$c){
 $brush=[Drawing.SolidBrush]::new((Ink $c))
 $f=[Drawing.Font]::new("Georgia",$size,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
 $g.DrawString($s,$f,$brush,[Drawing.PointF]::new(256,$y),$fmt)
 $brush.Dispose();$f.Dispose()
}
$gold="d8ac66";$iv="f5e7bd";$dk="211915"
for($i=0;$i -lt 16;$i++){
 $g.ResetTransform()
 $g.TranslateTransform(($i%4)*512,[math]::Floor($i/4)*512)
 $g.SetClip([Drawing.Rectangle]::new(0,0,512,512))
 $bg=@("764028","292b2c","40231b","2f2119","803320","21463e","c19859","283549","62311a","223a28","46251d","b08350","242223","292827","1b2726","3a5650")[$i]
 Rect $bg 0 0 512 512
 if($i -le 1){
  for($j=0;$j -lt 1700;$j++){
   $pen=[Drawing.Pen]::new([Drawing.Color]::FromArgb($r.Next(6,29),$(if($j%2){[Drawing.Color]::Black}else{[Drawing.Color]::BurlyWood})),($r.NextDouble()*2+.38))
   $x=$r.Next(-240,512);$y=$r.Next(512)
   $g.DrawBezier($pen,$x,$y,($x+85),($y+5),($x+145),($y-8),($x+310),($y+2))
   $pen.Dispose()
  }
  if($i -eq 1){
   Outline "14110f" 18 23 476 466 23
   Outline "766958" 34 40 444 432 6
   Outline "121518" 45 53 422 406 12
   Rect "8e8477" 59 458 395 5
  }
 }elseif($i -lt 4){
  foreach($y in @(4,130,256,382)){
   Rect "20150f" 0 $y 512 110
   for($x=3;$x -lt 506;){
    $w=$r.Next(21,56);$h=$r.Next(48,108)
    $c=@("4e2420","633d2e","99744b","5a3525","263b35","73563c","956441")[$r.Next(7)]
    $b=$y+109-$h
    Rect $c $x $b $w $h
    Rect "38211a" $x $b 4 $h
    Rect $gold ($x+5) ($b+5) ($w-7) 2
    Rect $gold ($x+5) ($y+99) ($w-7) 2
    if($r.Next(3)){Rect "cab489" ($x+6) ($b+15) ($w-10) 20;Rect $dk ($x+8) ($b+22) ($w-14) 4}
    $x+=$w+2
   }
   Rect "a97245" 0 ($y+110) 512 4
   Rect "67351e" 0 ($y+114) 512 9
  }
 }elseif($i -lt 8){
  Outline $gold 18 18 476 476 6
  Outline $gold 30 30 452 452 2
  foreach($x in @(41,439)){foreach($y in @(41,439)){Seal $gold $x $y 32 32;Seal $bg ($x+6) ($y+6) 20 20}}
  Seal $iv 187 58 138 138
  Seal $bg 194 65 124 124
  TitleLine "B" 123 92 $iv
  TitleLine (@("TEA","CEYLON","COCOA","COFFEE")[$i-4]) 256 85 $iv
  Rect $gold 106 313 300 4
  TitleLine "B O R O U G H" 363 36 $iv
  TitleLine "LONDON    S.E." 421 24 $iv
 }elseif($i -lt 11){
  Rect $gold 0 75 512 15
  Rect $gold 0 425 512 12
  Rect $iv 0 101 512 306
  Outline $bg 18 116 476 274 8
  TitleLine "No. 0$($i-7)" 194 76 $bg
  TitleLine "RESERVE" 283 65 $dk
  TitleLine "EST. 1887" 346 30 $bg
 }elseif($i -eq 11){
  Outline $dk 17 17 478 478 12
  Outline $iv 36 36 440 440 3
  Rect $iv 224 0 62 512;Rect $iv 0 224 512 62
  Seal "70271d" 191 191 130 130;TitleLine "B" 251 80 $gold
 }elseif($i -lt 15){
  Rect $gold 0 48 512 8;Rect $gold 0 456 512 8
  $g.ScaleTransform(1,4)
  TitleLine (@("G R O C E R","T E A S","P A N T R Y")[$i-12]) 63 63 $iv
 }else{
  foreach($y in @(38,96,384,432)){Rect $gold 0 $y 512 14}
  for($x=0;$x -lt 512;$x+=128){Seal $iv ($x+6) 132 116 220;Seal $bg ($x+18) 149 92 186;Seal $gold ($x+43) 188 42 103}
 }
 $g.ResetClip()
}
$bmp.Save((Join-Path $PSScriptRoot '../assets/borough/Stockroom.png'),[Drawing.Imaging.ImageFormat]::Png)
$g.Dispose();$bmp.Dispose()