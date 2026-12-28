@pragma once
module nil.std.image

import nil.std.core

# Reports whether this interpreter was linked with a QR encoder.
@intrinsic("image.qr_png_available")
pub fn qr_png_available() -> bool

# Encode 1..2048 bytes as a Medium-ECC QR code in a square indexed PNG.
# The size has an upper bound of 512 pixels and the margin is in symbol modules.
# Dark and light are grayscale palette samples from 0 through 255.
# The allocator checks that the requested image can hold whole modules.
@intrinsic("image.encode_qr_png")
pub fn encode_qr_png(payload: text, size: i64, margin: i64, dark: i64, light: i64) -> Result<array<u8>, text>
