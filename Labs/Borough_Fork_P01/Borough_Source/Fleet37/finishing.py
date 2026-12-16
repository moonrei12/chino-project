if suv or van:
 group('Side panels')
 for s in [-1,1]:
  for y in ([-.88,.233,1.179] if suv else [-1.24,-.132,1.419]):
   seam(s,y,.295,1.075 if suv else 1.213)
  for y in ([.059,1.026] if suv else [-.31,.077]):handle(s,y,.962 if suv else 1.085)
  box('Fascia',(s*(w-.022),0,.25),(.077,2*ax-2*r-.12,.144),.026)
  box('Alloy',(s*(w+.016),0,.281),(.012,2*ax-2*r-.28,.028),.005)
 group('Rear bumper')
 fascia('Fascia',1,0,.344,W-.174,.278,l+.013,.093)
 for s in [-1,1]:
  fascia('Red',1,s*(w-.286),.339,.199,.054,l+.021,.015)
  for j in [.32,.71]:rod('Seal',(s*j,l+.011,.422),(s*j,l+.024,.422),.016,14)
 fascia('Steel',1,0,.242,W-.704,.079,l+.022,.032)
 if suv:
  fascia('Fascia',1,0,.708,.711,.208,l+.008,.069)
  plate_at(1,l+.026,.7)
  for s in [-1,1]:line('Seal',[(s*.812,l+.008,.846),(s*.685,l+.008,.541),(s*.62,l+.011,.513),(0,l+.011,.513)],.008)
