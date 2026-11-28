# fastfetch logo

`der32.txt` is Genesis the tortoise, the DER/32 mascot (original drawing:
`docs/art/genesis.png`), as a fastfetch ASCII logo: 9 lines × 41 columns,
plain ASCII. `$1` is the outline, `$2` the eye.

```sh
mkdir -p ~/.config/fastfetch
cp der32.txt config.jsonc ~/.config/fastfetch/
fastfetch
```

Or try it without installing:

```sh
fastfetch --logo share/fastfetch/der32.txt --logo-type file \
    --logo-color-1 white --logo-color-2 yellow
```

Or just `upkg install fastfetch`: the DER/32 package carries a patch
(`ports/extra/fastfetch/der32.patch`) that makes fastfetch recognise DER/32
by itself: "DER/32 Genesis 0.1" as the OS, Genesis as the built-in logo
(`fastfetch -l der32` anywhere), and upkg's package count. Sending that
upstream is on the roadmap.
