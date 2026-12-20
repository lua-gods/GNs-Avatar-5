this library comtains all the common easing functions which recive a normalized value from 0-1, and returns their respective easings in return, 
> [!NOTE]
> that some methods contain extra parameters like back, bounce and elastic

## Supported Easings
```lua
  linear      function(t: number) 
  inQuad      outQuad      inOutQuad     outInQuad
  inCubic     outCubic     inOutCubic    outInCubic
  inQuart     outQuart     inOutQuart    outInQuart
  inQuint     outQuint     inOutQuint    outInQuint
  inSine      outSine      inOutSine     outInSine
  inExpo      outExpo      inOutExpo     outInExpo
  inCirc      outCirc      inOutCirc     outInCirc
  inElastic   outElastic   inOutElastic  outInElastic
  inBack      outBack      inOutBack     outInBack
  inBounce    outBounce    inOutBounce   outInBounce
```