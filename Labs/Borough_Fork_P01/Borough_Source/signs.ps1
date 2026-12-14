Add-Type -AssemblyName System.Drawing
$img=New-Object Drawing.Bitmap 1536,1024
$g=[Drawing.Graphics]::FromImage($img)
$g.Clear([Drawing.Color]::Black)
$g.TextRenderingHint='AntiAliasGridFit'
$font=[Drawing.Font]::new("Georgia",66,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
$fmt=[Drawing.StringFormat]::new()
$fmt.Alignment="Center"
$fmt.LineAlignment="Center"
$i=0
foreach($line in @('F L O W E R S','S T A T I O N E R Y','T E A   R O O M S','B O O K S E L L E R','T H E   C O P P E R   H A R E','P R O V I S I O N S','M A R K E T   H A L L','C O F F E E')){
 $g.DrawString($line,$font,[Drawing.Brushes]::White,[Drawing.RectangleF]::new(0,128*$i,1536,128),$fmt)
 $i++
}
$img.Save((Join-Path $PSScriptRoot '../assets/borough/Fascia.png'),[Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$font.Dispose()
$fmt.Dispose()
$img.Dispose()
# Painted shelf atlas. Six bays, separate glass reflections calculated by the game.
$bmp=[Drawing.Bitmap]::new(2048,1536)
$g=[Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode="AntiAlias"
$r=[Random]::new(4822)
function Paint-Shelf($c,$x,$y,$w,$h,$oval=$false){
 $brush=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#'+$c))
 if($oval){$g.FillEllipse($brush,[float]$x,[float]$y,[float]$w,[float]$h)}
 else{$g.FillRectangle($brush,[float]$x,[float]$y,[float]$w,[float]$h)}
 $brush.Dispose()
}
$wood=@('714535','674438','563628','654239')
$colors=@('84452f','807854','395352','63382a','4d3837','9f692e','85734f','82472b','544032','51432b','846247','475e48')
for ($i=0;$i -lt 6;$i++){
 $g.ResetTransform()
 $g.TranslateTransform((1024*($i%2)),(512*[math]::Floor($i/2)))
 Paint-Shelf '201a16' 0 0 1024 512
 for($k=0;$k -lt 4;$k++){
  $x=$k*256
  Paint-Shelf '553d2a' $x 0 10 512
  Paint-Shelf 'a47247' $x 0 2 512
  for($j=0;$j -lt 4;$j++){
   $y=80+$j*112
   Paint-Shelf '392a20' ($x+14) ($y-66) 238 69
   for($u=$x+18;$u -lt $x+222;){
    $col=$colors[$r.Next($colors.Length)]
    $w=$r.Next(13,39)
    $h=$r.Next(31,77)
    if($i -eq 3){$w=$r.Next(7,17)}
    if(($i -eq 4) -or ($i -eq 2)){
      $w=19
      $col=@('4c3219','253425','824223','3c251c')[$r.Next(4)]
      Paint-Shelf $col ($u+6) ($y-$h-17) 7 25
      Paint-Shelf 'b38b4e' ($u+6) ($y-$h-16) 7 5
    }
    Paint-Shelf $col $u ($y-$h) $w $h
    Paint-Shelf 'be9869' $u ($y-$h+2) $w 2
    Paint-Shelf 'ae8555' ($u+2) ($y-9) ($w-5) 1
    Paint-Shelf '2b221b' ($u+$w-3) ($y-$h) 3 $h
    if($i -ne 3){
      Paint-Shelf 'c9b083' ($u+2) ($y-$h*.66) ($w-5) ($h*.41)
      Paint-Shelf '6c4330' ($u+$w*.22) ($y-$h*.51) ($w*.53) 3
    }
    $u+=$w+1
   }
   Paint-Shelf '150f0b' ($x+8) ($y+5) 245 21
   Paint-Shelf $wood[$k] ($x+6) $y 250 9
   Paint-Shelf 'bf925b' ($x+8) $y 246 2
  }
 }
 Paint-Shelf '43291b' 0 420 1024 92
 Paint-Shelf 'b28750' 0 419 1024 6
 for($j=0;$j -lt 9;$j++){
   $x=55+$j*113
   if(($i -eq 0) -or (($i+$j)%4 -eq 0)){
    $y=396
    $h=$r.Next(61,245)
    for($k=0;$k -lt 79;$k++){
      $yy=$y-$r.Next($h)
      $xx=$x+$r.Next(-41,47)
      Paint-Shelf @('49501e','37381a','656431','42471f','6b7333')[$r.Next(5)] $xx $yy 19 14 $true
      if($k%6 -eq 0){Paint-Shelf @('e1c48f','d69141','bd6a41')[$r.Next(3)] $xx $yy 12 11 $true}
    }
    Paint-Shelf '99593a' ($x-29) 369 67 48
    Paint-Shelf 'c08358' ($x-33) 363 76 12
   }else{
    $h=$r.Next(27,69)
    Paint-Shelf $colors[$r.Next(8)] ($x-38) (416-$h) 94 $h
    Paint-Shelf 'bc8655' ($x-38) (414-$h) 94 4
    Paint-Shelf 'd3bc86' ($x-16) (424-$h) 45 12
   }
 }
}
$bmp.Save((Join-Path $PSScriptRoot '../assets/borough/Showcase.png'),[Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$bmp.Dispose()