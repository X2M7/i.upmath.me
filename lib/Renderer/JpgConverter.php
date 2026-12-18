<?php
/**
 * @copyright 2026 Roman Parpalak
 * @license   http://www.opensource.org/licenses/mit-license.php MIT
 * @package   Upmath Latex Renderer
 * @link      https://i.upmath.me
 */

namespace S2\Tex\Renderer;

use S2\Tex\Helper;
use Symfony\Component\Process\Process;

class JpgConverter
{
	private const MAX_PIXELS = 12_000_000;
	private const MAX_PNG_BYTES = 16 * 1024 * 1024;

	public function convert(string $svgFileName): string
	{
		// Rasterize at the same resolution and on the same white background as before.
		$process = new Process([
			'/usr/bin/rsvg-convert', '-d', '288', '-p', '288', '-b', 'white', '-f', 'png', '--', $svgFileName,
		]);
		$process->setTimeout(8);
		Helper::newRelicProfileDataStore(
			static fn () => $process->mustRun(),
			'shell',
			'rsvg-convert'
		);

		$png = $process->getOutput();
		$dimensions = strlen($png) <= self::MAX_PNG_BYTES ? @getimagesizefromstring($png) : false;
		if ($dimensions === false || $dimensions[2] !== IMAGETYPE_PNG
			|| $dimensions[0] < 1 || $dimensions[1] < 1
			|| $dimensions[0] > intdiv(self::MAX_PIXELS, $dimensions[1])) {
			throw new \RuntimeException('Raster output is invalid or too large.');
		}

		$image = @imagecreatefromstring($png);
		if ($image === false) {
			throw new \RuntimeException('Cannot decode raster output.');
		}
		$stream = fopen('php://temp', 'w+b');
		if ($stream === false) {
			throw new \RuntimeException('Cannot open JPEG output stream.');
		}
		try {
			if (!imagejpeg($image, $stream, 98) || !rewind($stream)) {
				throw new \RuntimeException('Cannot encode JPEG output.');
			}
			$jpeg = stream_get_contents($stream);
			if ($jpeg === false || !str_starts_with($jpeg, "\xFF\xD8") || !str_ends_with($jpeg, "\xFF\xD9")) {
				throw new \RuntimeException('Incomplete JPEG output.');
			}

			return $jpeg;
		} finally {
			fclose($stream);
		}
	}
}
