<?php
/**
 * Autotest runner.
 *
 * @copyright 2024 Roman Parpalak
 * @license   http://www.opensource.org/licenses/mit-license.php MIT
 * @package   Upmath Latex Renderer
 * @link      https://i.upmath.me
 */

declare(strict_types=1);

use Katzgrau\KLogger\Logger;
use S2\Tex\Renderer\Renderer;
use S2\Tex\Templater;
use S2\Tex\Tester;
use Symfony\Component\Process\Process;

require __DIR__ . '/../vendor/autoload.php';
require __DIR__ . '/../config.php';

$isDebug = false;
error_reporting(E_ALL);

$tmpDir = 'tmp/';

// Setting up external commands
define('LATEX_COMMAND', TEX_PATH . 'latex');
define('DVISVG_COMMAND', TEX_PATH . 'dvisvgm %1$s -o %1$s.svg -n --exact -v0 --zoom=' . OUTER_SCALE);
define('SVG2PNG_COMMAND', 'rsvg-convert %1$s -z 4 -b white'); // stdout, 4x zoom

echo "\n", 'Using ', TEX_PATH, "\n\n";

$templater = new Templater(TPL_DIR);
$renderer  = new Renderer($templater, $tmpDir, TEX_PATH, LATEX_COMMAND, DVISVG_COMMAND);
$renderer
	->setLogger(new Logger('log/'))
	->setIsDebug($isDebug)
;

$tester = new Tester($renderer, 'src/*.tex', 'result/', SVG2PNG_COMMAND);
$tester->run(['svg']);

echo "\n", "Renderer\n";
$ok = $tester->compareResults('expected/');

$httpDir = 'result/svgo-http/';
$cliDir = 'result/svgo-cli/';
foreach ([$httpDir, $cliDir] as $dir) {
	if (!is_dir($dir) && !mkdir($dir)) {
		throw new RuntimeException('Could not create ' . $dir);
	}
}

$port = getenv('NODE_PORT') ?: '8800';
$service = new Process(['node', __DIR__ . '/../src/http-svgo.js'], null, ['NODE_PORT' => $port], null, 10);
$service->start();

try {
	if (!$service->waitUntil(static fn(string $type, string $output): bool =>
		$type === Process::OUT && str_contains($output, 'HTTP SVGO Server is running')
	)) {
		throw new RuntimeException('Could not start HTTP SVGO: ' . $service->getErrorOutput());
	}

	foreach (glob('result/*.svg') as $input) {
		$name = basename($input);
		$context = stream_context_create(['http' => [
			'method' => 'POST',
			'header' => 'Content-Type: image/svg+xml',
			'content' => file_get_contents($input),
			'timeout' => 5,
		]]);
		$svg = file_get_contents('http://127.0.0.1:' . $port . '/', false, $context);
		if ($svg === false || $svg === '' || file_put_contents($httpDir . $name, $svg) === false) {
			throw new RuntimeException('HTTP SVGO failed for ' . $name);
		}

		(new Process([SVGO_PATH . '/svgo', '-i', $input, '-o', $cliDir . $name], null, null, null, 10))->mustRun();
	}
} finally {
	$service->stop();
}

// SVGO rounds SVG coordinates, which can slightly change antialiased edges.
$maxColorError = 0.001;
echo "\n", "SVGO HTTP\n";
$ok = $tester->compareResults('expected/', $httpDir, $maxColorError) && $ok;

echo "\n", "SVGO CLI\n";
$ok = $tester->compareResults('expected/', $cliDir, $maxColorError) && $ok;

exit($ok ? 0 : 1);
