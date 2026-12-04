require "test_helper"

class ScannerTest < Test::Unit::TestCase
  def test_no_strscan
    lib = File.expand_path("../lib", __dir__)
    script = 'require "perfect_toml"; PerfectTOML.parse("a = 1"); print defined?(StringScanner).inspect'
    out = IO.popen([RbConfig.ruby, "--disable-gems", "-I", lib, "-e", script], &:read)
    assert_equal("nil", out)
  end

  def test_non_string_source
    assert_raise(TypeError.new("no implicit conversion of nil into String")) { PerfectTOML.parse(nil) }
    assert_raise(TypeError.new("no implicit conversion of Integer into String")) { PerfectTOML.parse(42) }

    src = Object.new
    def src.to_str = "a = 1"
    assert_equal({ "a" => 1 }, PerfectTOML.parse(src))
  end

  def test_invalid_byte_sequence
    assert_raise(ArgumentError.new("invalid byte sequence in UTF-8")) { PerfectTOML.parse("a = \"\xff\"") }
    assert_raise(ArgumentError.new("invalid byte sequence in UTF-8")) { PerfectTOML.parse("a = 1 # \xc3") }
  end

  def test_incompatible_encoding
    assert_raise(Encoding::CompatibilityError) { PerfectTOML.parse("a = 1".encode("UTF-16LE")) }
  end

  def test_source_encoding
    assert_equal(Encoding::UTF_8, PerfectTOML.parse("a = \"\u3042\"")["a"].encoding)
    assert_equal(Encoding::US_ASCII, PerfectTOML.parse("a = 'x'".encode("US-ASCII"))["a"].encoding)
    assert_equal({ "a" => "\xff".b }, PerfectTOML.parse("a = \"\xff\"".b))
  end

  def test_multibyte
    assert_equal({ "\u65e5\u672c" => "\u8a9e\u{1f600}" }, PerfectTOML.parse("\"\u65e5\u672c\" = '\u8a9e\u{1f600}' # \u00e9\n"))
    assert_equal({ "a" => "\u00e9\n\u65e5" }, PerfectTOML.parse("a = \"\"\"\n\u00e9\n\u65e5\"\"\""))
    assert_parse_error("unexpected character found: \"\\xE6\" at line 2 column 5") { PerfectTOML.parse("# \u00e9\na = \u65e5") }
  end

  def test_keyword_boundary
    ["true", "false", "inf", "nan"].each do |keyword|
      assert_parse_error("unexpected identifier found: #{ (keyword + "x").dump } at line 1 column 5") { PerfectTOML.parse("a = #{ keyword }x") }
      assert_parse_error("unexpected identifier found: #{ (keyword + "_").dump } at line 1 column 5") { PerfectTOML.parse("a = #{ keyword }_") }
      assert_parse_error("unexpected identifier found: #{ keyword.dump } at line 1 column 5") { PerfectTOML.parse("a = #{ keyword }\u00e9") }
    end
    assert_parse_error("unexpected character found: \"+\" at line 1 column 5") { PerfectTOML.parse("a = +infx") }
    assert_parse_error("unexpected identifier found: \"-nan\" at line 1 column 5") { PerfectTOML.parse("a = -nan\u00e9") }
    assert_equal({ "a" => [true, false, Float::INFINITY, -Float::INFINITY] }, PerfectTOML.parse("a = [true,false,+inf,-inf]"))
  end

  def test_number_like
    assert_equal({ "a" => [0, 1979, 5.0e-1, 255, 8, 2] }, PerfectTOML.parse("a = [0, 1979, 0.5, 0xff, 0o10, 0b10]"))
    assert_parse_error("unexpected identifier found: \"x\" at line 1 column 6") { PerfectTOML.parse("a = 0x") }
    assert_parse_error("unexpected identifier found: \"_1\" at line 1 column 6") { PerfectTOML.parse("a = 0_1") }
    assert_parse_error("unexpected character found: \".\" at line 1 column 6") { PerfectTOML.parse("a = 1.e5") }
    assert_parse_error("unexpected identifier found: \"e\" at line 1 column 6") { PerfectTOML.parse("a = 1e") }
    assert_parse_error("unexpected character found: \"+\" at line 1 column 5") { PerfectTOML.parse("a = +") }
    assert_parse_error("unexpected character found: \":\" at line 1 column 9") { PerfectTOML.parse("a = 1979:05") }
  end

  def test_unterminated_header
    assert_parse_error("unexpected character found: \"]\" at line 1 column 4") { PerfectTOML.parse("[[a]") }
    assert_parse_error("unexpected end at line 1 column 3") { PerfectTOML.parse("[a") }
  end
end
