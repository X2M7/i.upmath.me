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

chdir(__DIR__);
$tmpDir = __DIR__ . '/tmp/';

// Setting up external commands
define('LATEX_COMMAND', TEX_PATH . 'latex');
define('DVISVG_COMMAND', TEX_PATH . 'dvisvgm %1$s -o %1$s.svg -n --exact -v0 --zoom=' . OUTER_SCALE);
define('SVG2PNG_COMMAND', 'rsvg-convert %1$s -z 4 -b white'); // stdout, 4x zoom

echo "\n", 'Using ', TEX_PATH, "\n\n";

$templater = new Templater(TPL_DIR);
// Give offline TeX fixtures extra time on slow runners, without changing web requests.
$renderer  = new Renderer($templater, $tmpDir, TEX_PATH, LATEX_COMMAND, DVISVG_COMMAND, latexTimeout: 45);
$renderer
	->setLogger(new Logger('log/'))
	->setIsDebug($isDebug)
;

$tester = new Tester($renderer, 'src/*.tex', 'result/', SVG2PNG_COMMAND);
// Exercise both optimizers independently of the installed TeX distribution.
$inputDir = 'expected/';
$ok = true;
if (!in_array('--svgo-only', $argv, true)) {
	$tester->run(['svg']);
	echo "\n", "Renderer\n";
	$ok = $tester->compareResults('expected/');
	$inputDir = 'result/';
}

$httpDir = 'result/svgo-http/';
$cliDir = 'result/svgo-cli/';
foreach ([$httpDir, $cliDir] as $dir) {
	if (!is_dir($dir) && !mkdir($dir)) {
		throw new RuntimeException('Could not create ' . $dir);
	}
}

$svgoUrl = 'http://127.0.0.1:' . (defined('HTTP_SVGO_PORT') ? HTTP_SVGO_PORT : '8800') . '/';
echo "\n", 'Using HTTP SVGO at ', $svgoUrl, "\n";
$sources = glob('src/*.tex');
if (!$sources) {
	throw new RuntimeException('No test fixtures found.');
}
foreach ($sources as $source) {
	$name = basename($source, '.tex') . '.svg';
	$input = $inputDir . $name;
	$context = stream_context_create(['http' => [
		'method' => 'POST',
		'header' => 'Content-Type: image/svg+xml',
		'content' => file_get_contents($input),
		'timeout' => 5,
	]]);
	$svg = file_get_contents($svgoUrl, false, $context);
	if ($svg === false || $svg === '' || file_put_contents($httpDir . $name, $svg) === false) {
		throw new RuntimeException('HTTP SVGO failed for ' . $name . ' at ' . $svgoUrl);
	}

	(new Process([SVGO_PATH . '/svgo', '-i', $input, '-o', $cliDir . $name], null, null, null, 10))->mustRun();
}

// SVGO rounds SVG coordinates, which can slightly change antialiased edges.
$maxColorError = 0.001;
echo "\n", "SVGO HTTP\n";
$ok = $tester->compareResults('expected/', $httpDir, $maxColorError) && $ok;

echo "\n", "SVGO CLI\n";
$ok = $tester->compareResults('expected/', $cliDir, $maxColorError) && $ok;

exit($ok ? 0 : 1);
