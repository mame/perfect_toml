# PerfectTOML Changelog

## Unreleased

* Scan the source in pure Ruby, without StringScanner and Regexp (the gem no longer requires strscan)

## 0.9.1 / 2026-02-26

* Add preliminary support for TOML 1.1.0 (`PerfectTOML.parse(str, version: "1.1")`)
* Improve the performance of datetime parsing
* Encode empty arrays correctly
* Prevent frozen-string-literal warnings
* Drop Ruby 2.7 and 3.0 support

## 0.9.0 / 2022-07-17

* First release.
