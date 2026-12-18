<?php

declare(strict_types=1);

require __DIR__ . '/../vendor/autoload.php';

if (PHP_SAPI !== 'cli') {
    exit(1);
}

function check(bool $expected, string $message): void
{
    if (!$expected) {
        throw new RuntimeException($message);
    }
}

// A normal SVG has a white background and a visible red center in JPEG.
$path = tempnam(sys_get_temp_dir(), 'upmath-jpeg-');
if ($path === false) {
    throw new RuntimeException('Cannot allocate test input');
}
try {
    check(file_put_contents($path, '<svg xmlns="http://www.w3.org/2000/svg" width="1in" height="0.5in">'
        . '<rect x="35%" y="30%" width="30%" height="40%" fill="#c04030"/></svg>') !== false, 'Fixture write failed');
    $bytes = (new S2\Tex\Renderer\JpgConverter())->convert($path);
    $shape = getimagesizefromstring($bytes);
    check($shape !== false && $shape[0] === 288 && $shape[1] === 144 && $shape[2] === IMAGETYPE_JPEG, 'JPEG dimensions or format changed');
    $im = imagecreatefromstring($bytes);
    check($im !== false, 'JPEG did not decode');
    $white = imagecolorsforindex($im, imagecolorat($im, 4, 4));
    $red = imagecolorsforindex($im, imagecolorat($im, 144, 72));
    check(min($white['red'], $white['green'], $white['blue']) >= 250, 'Background is not white');
    check(abs($red['red'] - 192) < 12 && abs($red['green'] - 64) < 12 && abs($red['blue'] - 48) < 12, 'Fill color changed');
    echo "PASS: JPEG decodes with expected dimensions, white background and fill color\n";
} finally {
    unlink($path);
}
