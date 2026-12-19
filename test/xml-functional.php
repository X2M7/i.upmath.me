<?php

function check(bool $condition, string $test): void {
    if (!$condition) {
        throw new RuntimeException($test);
    }
    echo "PASS: ", $test, PHP_EOL;
}

$doc = new DOMDocument('1.0', 'UTF-8');
check($doc->loadXML(<<<'XML'
<!DOCTYPE book [
  <!ELEMENT book (title,chapter)>
  <!ELEMENT title (#PCDATA)>
  <!ELEMENT chapter (#PCDATA)>
  <!ATTLIST chapter n CDATA #REQUIRED>
]>
<book><title>数学与物理</title><chapter n="1">Café &amp; 茶</chapter></book>
XML, LIBXML_NONET), 'Load local XML with an internal DTD');
check($doc->validate(), 'Validate a normal document against its DTD');
$path = new DOMXPath($doc);
check($path->evaluate('string(/book/chapter[@n="1"])') === 'Café & 茶', 'Query a chapter with XPath');
$roundtrip = new DOMDocument();
check($roundtrip->loadXML($doc->saveXML(), LIBXML_NONET), 'Serialize and reload XML');
check($roundtrip->getElementsByTagName('title')->item(0)->textContent === '数学与物理', 'Preserve Unicode text');
