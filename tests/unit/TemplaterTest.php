<?php

namespace S2\Tex\Test\unit;

use Codeception\Test\Unit;
use S2\Tex\Templater;

class TemplaterTest extends Unit
{
	public function testDocumentIncludesGraphicxPackage(): void
	{
		$templater = new Templater(__DIR__ . '/../../tpl/');
		$formula   = $templater->run('x^2');

		$this->assertStringContainsString('\\usepackage{graphicx}', $formula->getText());
		$this->assertStringContainsString("x^2$}\n", $formula->getText());
	}

	public function testHangulDoesNotUseTheChineseFont(): void
	{
		$templater = new Templater(__DIR__ . '/../../tpl/');
		$korean = $templater->run("\\text{\u{D55C}}")->getText();
		$this->assertStringContainsString('\usepackage{kotex}', $korean);
		$this->assertStringNotContainsString('\usepackage{CJKutf8}', $korean);
		$this->assertStringNotContainsString('\begin{CJK}', $korean);
		$this->assertStringNotContainsString('\end{CJK}', $korean);

		$chinese = $templater->run("\\text{\u{4E2D}}")->getText();
		$this->assertStringContainsString('\usepackage{CJKutf8}', $chinese);
		$this->assertStringContainsString('\begin{CJK}{UTF8}{gbsn}', $chinese);
		$this->assertStringContainsString('\end{CJK}', $chinese);
		$this->assertStringNotContainsString('\usepackage{kotex}', $chinese);
	}
}
