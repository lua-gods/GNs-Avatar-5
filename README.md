# How to Setup Properly

- you must atleast have git installed
- then run:

```bash
git clone -b future --recurse-submodules https://github.com/lua-gods/GNs-Avatar-5
```

but if you already git cloned and and came back crawling here for not reading this lmao, run these:

```bash
git submodule init
git submodule update
```

if you want to update your copy of my avatar, run this:
```bash
git pull && git submodule update
```

# Layout

| Path     | Purpose                                                                                         |
| -------- | ----------------------------------------------------------------------------------------------- |
| core     | also gets automatically executed, but it has priority over **auto**                             |
| auto     | scripts that automatically get executed on initialization, its where all my generic scripts are |
| lib      | where my libraries are, or the scripts that you might have known are located at                 |
| textures | its.. where my textures are at                                                                  |
| .\*      | these are folders that contain files that figura never touches, they serve as my archive        |

# License
 each script I made has the license written at the top