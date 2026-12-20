Easily transition between two numbers with a given duration of time and an optional easing animation

## Quick Demo
```lua
local Tween = require("lib.tween")

-- create a new tween
local transition = Tween.new{
    from = 0, -- starting value
    to = 1, -- ending value
    duration = 1, -- how long it takes in seconds
    tick = function (v) print(v) end, -- called every update
    onFinish = function (v) print(v) end, -- called when done
    easing = "linear", -- the easing name or an easing function
}
```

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

## Whats new
- all easing functions are now normalized [0 - 1], which makes all the easing functions readable
- you can now `stop()` or `skip()` tweens
- tween instantiation uses way less instructions now
- the library now "sleeps" (uses absolutely no instructions) when no tweens need to be processed, this was broken in the old one
-this  uses `RENDER` instructions instead of `WORLD_RENDER` instructions, expect to be able to use more tweens on high than before
- you can now supply your own normalized easing function `fun(t: number): number` as an easing argument