/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.infrastructure.tests.config_test;

version (unittest):

import std.exception : assertThrown;
import std.json : parseJSON;
import uim.tabulator.infrastructure.configuration.app_config;
import uim.tabulator.presentation.cli.options;

unittest // precedence: defaults < file < environment < command line
{
    auto c = AppConfig.load("does-not-exist.json");
    assert(c.loopback && !c.tls);
    c.apply(parseJSON(`{"port": 9001, "dataDir": "/a"}`));
    c.applyEnvironment(["DTABS_PORT": "9002", "DTABS_BIND_ADDRESS": "0.0.0.0", "DTABS_TLS_KEY": "k"]);
    assert(c.port == 9002 && c.libraryDir == "/a" && !c.loopback && c.tlsKey == "k");
    assertThrown(c.validate, "certificate without key");
    c.tlsKey = "";
    immutable o = parseCommandLine(["d-tabs", "--port=9003", "--lang=ja", "--mode=server"], c);
    assert(c.port == 9003 && c.language == "ja" && c.mode == "server" && o.languageGiven);
    assertThrown(parseCommandLine(["d-tabs", "--mode=x"], c));
    c.mode = "server";
    assertThrown(parseCommandLine(["d-tabs", "--lang=it"], c));
}
