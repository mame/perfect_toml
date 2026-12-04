# MIT License
#
# Copyright (c) 2022 Yusuke Endoh
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.

module PerfectTOML
  VERSION = "0.9.1"

  class LocalDateTimeBase
    def to_inline_toml
      to_s
    end

    def inspect
      "#<#{ self.class } #{ to_s }>"
    end

    def pretty_print(q)
      q.text inspect
    end

    def ==(other)
      self.class == other.class &&
        [:year, :month, :day, :hour, :min, :sec].all? do |key|
          !respond_to?(key) || (send(key) == other.send(key))
        end
    end

    include Comparable

    def <=>(other)
      return nil if self.class != other.class
      [:year, :month, :day, :hour, :min, :sec].each do |key|
        next unless respond_to?(key)
        cmp = send(key) <=> other.send(key)
        return cmp if cmp != 0
      end
      return 0
    end
  end

  # Represents TOML's Local Date-Time
  #
  # See https://toml.io/en/v1.0.0#local-date-time
  class LocalDateTime < LocalDateTimeBase
    def initialize(*args)
      @date = args[0].is_a?(LocalDate) ? args.shift : LocalDate.new(args.shift, args.shift, args.shift)
      @time = args[0].is_a?(LocalTime) ? args.shift : LocalTime.new(args.shift, args.shift, args.shift)
      raise ArgumentError, "wrong number of arguments" unless args.empty?
    end

    def year = @date.year
    def month = @date.month
    def day = @date.day
    def hour = @time.hour
    def min = @time.min
    def sec = @time.sec

    # Converts to a Time object with the local timezone.
    #
    #   ldt = PerfectTOML::LocalDateTime.new(1970, 1, 1, 2, 3, 4)
    #   ldt.to_time #=> 1970-01-01 02:03:04 +0900
    #
    # You can specify timezone by passing an argument.
    #
    #   ldt.to_time("UTC")    #=> 1970-01-01 02:03:04 UTC
    #   ldt.to_time("+00:00") #=> 1970-01-01 02:03:04 +0000
    def to_time(zone = nil)
      Time.new(@date.year, @date.month, @date.day, @time.hour, @time.min, @time.sec, zone)
    end

    # Returns a string representation in RFC 3339 format
    #
    #   ldt = PerfectTOML::LocalDateTime.new(1970, 1, 1, 2, 3, 4)
    #   ldt.to_s #=> 1970-01-01T02:03:04
    def to_s
      "#{ @date }T#{ @time }"
    end
  end

  # Represents TOML's Local Date
  #
  # See https://toml.io/en/v1.0.0#local-date
  class LocalDate < LocalDateTimeBase
    DAYS_IN_MONTH = [31, nil, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    def initialize(year, month, day)
      @year = year.to_i
      @month = month.to_i
      raise ArgumentError, "month must be in 1..12" unless 1 <= @month && @month <= 12
      @day = day.to_i
      max_day = DAYS_IN_MONTH[@month - 1] || (@year % 4 == 0 && (@year % 100 != 0 || @year % 400 == 0) ? 29 : 28)
      raise ArgumentError, "day must be in 1..#{ max_day }" unless 1 <= @day && @day <= max_day
    end

    attr_reader :year, :month, :day

    # Converts to a Time object with the local timezone.
    # Its time will be 00:00:00.
    #
    #   ld = PerfectTOML::LocalDate.new(1970, 1, 1)
    #   ld.to_time #=> 1970-01-01 00:00:00 +0900
    #
    # You can specify timezone by passing an argument.
    #
    #   ld.to_time("UTC")    #=> 1970-01-01 00:00:00 UTC
    #   ld.to_time("+00:00") #=> 1970-01-01 00:00:00 +0000
    def to_time(zone = nil)
      Time.new(@year, @month, @day, 0, 0, 0, zone)
    end

    # Returns a string representation in RFC 3339 format
    #
    #   ld = PerfectTOML::LocalDate.new(1970, 1, 1)
    #   ld.to_s #=> 1970-01-01
    def to_s
      "%04d-%02d-%02d" % [@year, @month, @day]
    end
  end

  # Represents TOML's Local Time
  #
  # See https://toml.io/en/v1.0.0#local-time
  class LocalTime < LocalDateTimeBase
    def initialize(hour, min, sec)
      @hour = hour.to_i
      raise ArgumentError, "hour must be in 0..23" unless 0 <= @hour && @hour <= 23
      @min = min.to_i
      raise ArgumentError, "min must be in 0..59" unless 0 <= @min && @min <= 59
      @sec = Numeric === sec ? sec : sec.include?(".") ? Rational(sec) : sec.to_i
      raise ArgumentError, "sec must be in 0..60" unless 0 <= @sec && @sec <= 60
    end

    attr_reader :hour, :min, :sec

    # Converts to a Time object with the local timezone.
    # You need to specify year, month, and day.
    #
    #   ld = PerfectTOML::LocalTime.new(2, 3, 4)
    #   ld.to_time(1970, 1, 1) #=> 1970-01-01 02:03:04 +0900
    #
    # You can specify timezone by passing the fourth argument.
    #
    #   ld.to_time(1970, 1, 1, "UTC")    #=> 1970-01-01 02:03:04 UTC
    #   ld.to_time(1970, 1, 1, "+00:00") #=> 1970-01-01 02:03:04 +0000
    def to_time(year, month, day, zone = nil)
      Time.new(year, month, day, @hour, @min, @sec, zone)
    end

    # Returns a string representation in RFC 3339 format
    #
    #   lt = PerfectTOML::LocalTime.new(2, 3, 4)
    #   lt.to_s #=> 02:03:04
    def to_s
      s = "%02d:%02d:%02d" % [@hour, @min, @sec]
      s << ("%11.9f" % (@sec - @sec.floor))[1..] unless Integer === @sec
      s
    end
  end

  # call-seq:
  #
  #   parse(toml_src, version: String, symbolize_names: boolean) -> Object
  #
  # Decodes a TOML string.
  #
  #   PerfectTOML.parse("key = 42")  #=> { "key" => 42 }
  #
  #   src = <<~END
  #     [foo]
  #     bar = "baz"
  #   END
  #   PerfectTOML.parse(src)  #=> { "foo" => { "bar" => "baz" } }
  #
  # The keyword `version` specifies the TOML version to parse.
  # Supported versions are "1.0.0" and "1.1.0".
  # Defaults to "1.0.0", but the default will change in future releases.
  #
  # All keys in the Hash are String by default.
  # If a keyword `symbolize_names` is specficied as truthy,
  # all keys in the Hash will be Symbols.
  #
  #   PerfectTOML.parse("key = 42", symbolize_names: true)  #=> { :key => 42 }
  #
  #   src = <<~END
  #     [foo]
  #     bar = "baz"
  #   END
  #   PerfectTOML.parse(src, symbolize_names: true)  #=> { :key => { :bar => "baz" } }
  def self.parse(toml_src, version: "1.0.0", symbolize_names: false)
    case version
    when "1.0", "1.0.0" then version = :TOML_1_0_0
    when "1.1", "1.1.0" then version = :TOML_1_1_0
    else
      raise ArgumentError, "unsupported TOML version: #{ version.inspect }"
    end
    Parser.new(toml_src, version, symbolize_names).parse
  end

  # call-seq:
  #
  #   load_file(filename, symbolize_names: boolean) -> Object
  #
  # Loads a TOML file.
  #
  #   # test.toml
  #   #   key = 42
  #   PerfectTOML.load_file("test.toml") #=> { "key" => 42 }
  #
  # See PerfectTOML.parse for options.
  def self.load_file(io, **opts)
    io = File.open(io, encoding: "UTF-8") unless IO === io

    parse(io.read, **opts)
  end

  # call-seq:
  #
  #   generate(hash, sort_keys: false, use_literal_string: false, use_multiline_string: false, use_dot: false) -> String
  #
  # Encode a Hash in TOML format.
  #
  #   PerfectTOML.generate({ key: 42 })
  #   # output:
  #   #   key = 42
  #
  # The order of hashes are respected by default.
  # If you want to sort them, you can use +sort_keys+ keyword:
  #
  #   PerfectTOML.generate({ z: 1, a: 2 })
  #   # output:
  #   #   z = 1
  #   #   a = 2
  #
  #   PerfectTOML.generate({ z: 1, a: 2 }, sort_keys: true)
  #   # output:
  #   #   a = 2
  #   #   z = 1
  #
  # By default, all strings are quoted by quotation marks.
  # If +use_literal_string+ keyword is specified as truthy,
  # it prefers a literal string quoted by single quotes:
  #
  #   PerfectTOML.generate({ a: "foo" })
  #   # output:
  #   #   a = "foo"
  #
  #   PerfectTOML.generate({ a: "foo" }, use_literal_string: true)
  #   # output:
  #   #   a = 'foo'
  #
  # Multiline strings are not used by default.
  # If +use_multiline_string+ keyword is specified as truthy,
  # it uses a multiline string if the string contains a newline.
  #
  #   PerfectTOML.generate({ a: "foo\nbar" })
  #   # output:
  #   #   a = "foo\nbar"
  #
  #   PerfectTOML.generate({ a: "foo\nbar" }, use_multiline_string: true)
  #   # output:
  #   #   a = """
  #   #   foo
  #   #   bar"
  #
  # By default, dotted keys are used only in a header.
  # If +use_dot+ keyword is specified as truthy,
  # it uses a dotted key only when a subtree does not branch.
  #
  #   PerfectTOML.generate({ a: { b: { c: { d: 42 } } } })
  #   # output:
  #   #   [a.b.c]
  #   #   d = 42
  #
  #   PerfectTOML.generate({ a: { b: { c: { d: 42 } } } }, use_dot: true)
  #   # output:
  #   #   a.b.c.d = 42
  def self.generate(hash, **opts)
    out = +""
    Generator.new(hash, out, **opts).generate
    out
  end

  # call-seq:
  #
  #   save_file(filename, hash, symbolize_names: boolean) -> Object
  #
  # Saves a Hash into a file in TOML format.
  #
  #   PerfectTOML.save_file("out.toml", { key: 42 })
  #   # out.toml
  #   #   key = 42
  #
  # See PerfectTOML.generate for options.
  def self.save_file(io, hash, **opts)
    io = File.open(io, mode: "w", encoding: "UTF-8") unless IO === io
    Generator.new(hash, io, **opts).generate
  ensure
    io.close
  end

  class ParseError < StandardError; end

  class Parser # :nodoc:
    # The parser reads the source one byte at a time with String#getbyte and
    # String#byteslice. It uses neither StringScanner nor Regexp, so no byte
    # of the source reaches the strscan extension or the regexp engine.
    #
    # Every delimiter of TOML is an ASCII character, and no byte of a
    # multibyte UTF-8 character is in the ASCII range, so reading bytes gives
    # the same result as reading characters.

    # Classes of bytes, as bit flags in BYTE_CLASS
    BARE_KEY           = 1 << 0  # A-Za-z0-9_-
    DIGIT              = 1 << 1  # 0-9
    HEX_DIGIT          = 1 << 2  # 0-9A-Fa-f
    OCT_DIGIT          = 1 << 3  # 0-7
    BIN_DIGIT          = 1 << 4  # 0-1
    WORD               = 1 << 5  # A-Za-z0-9_ and all non-ASCII bytes
    COMMENT            = 1 << 6  # body of a comment
    BASIC              = 1 << 7  # body of a basic string
    LITERAL            = 1 << 8  # body of a literal string
    ML_BASIC           = 1 << 9  # body of a multiline basic string, except CR
    ML_LITERAL         = 1 << 10 # body of a multiline literal string, except CR
    ML_BASIC_OR_CR     = 1 << 11 # ML_BASIC and CR (TOML v1.0.0 allows a bare CR)
    ML_LITERAL_OR_CR   = 1 << 12 # ML_LITERAL and CR

    # The index of BYTE_CLASS for the end of the source
    EOS = 256

    BYTE_CLASS = Array.new(257) do |b|
      next 0 if b == EOS

      alpha = (0x41 <= b && b <= 0x5a) || (0x61 <= b && b <= 0x7a)
      digit = 0x30 <= b && b <= 0x39
      # control characters that no string or comment may contain
      control = b <= 0x08 || (0x0b <= b && b <= 0x0c) || (0x0e <= b && b <= 0x1f) || b == 0x7f
      newline = b == 0x0a || b == 0x0d

      flags = 0
      flags |= BARE_KEY if alpha || digit || b == 0x5f || b == 0x2d
      flags |= DIGIT if digit
      flags |= HEX_DIGIT if digit || (0x41 <= b && b <= 0x46) || (0x61 <= b && b <= 0x66)
      flags |= OCT_DIGIT if 0x30 <= b && b <= 0x37
      flags |= BIN_DIGIT if b == 0x30 || b == 0x31
      flags |= WORD if alpha || digit || b == 0x5f || b >= 0x80
      unless control
        flags |= COMMENT unless newline
        flags |= BASIC unless newline || b == 0x22 || b == 0x5c
        flags |= LITERAL unless newline || b == 0x27
        flags |= ML_BASIC unless b == 0x0d || b == 0x22 || b == 0x5c
        flags |= ML_LITERAL unless b == 0x0d || b == 0x27
        flags |= ML_BASIC_OR_CR unless b == 0x22 || b == 0x5c
        flags |= ML_LITERAL_OR_CR unless b == 0x27
      end
      flags
    end.freeze

    def initialize(src, version, symbolize_names)
      str = String.try_convert(src)
      unless str
        name = src.nil? || src == true || src == false ? src.inspect : src.class
        raise TypeError, "no implicit conversion of #{ name } into String"
      end
      unless str.encoding.ascii_compatible?
        raise Encoding::CompatibilityError, "incompatible encoding: #{ str.encoding }"
      end
      raise ArgumentError, "invalid byte sequence in #{ str.encoding }" unless str.valid_encoding?

      @src = str
      @pos = 0
      @symbolize_names = symbolize_names
      @root_node = @topic_node = Node.new(1, nil)

      @toml_1_0 = version == :TOML_1_0_0
      @omitted_seconds = @toml_1_0 ? nil : "0"
      @allow_newline_in_inline_table = !@toml_1_0
    end

    def parse
      parse_toml
    end

    private

    # error handling

    def error(msg)
      prev = @src.byteslice(0, @pos)
      last_newline = prev.rindex("\n")
      bol = last_newline ? prev[0, last_newline + 1].bytesize : 0
      lineno = prev.count("\n") + 1
      column = @pos - bol + 1
      raise ParseError, "#{ msg } at line %d column %d" % [lineno, column]
    end

    def unterminated_string_error
      error "unterminated string"
    end

    def unexpected_error
      error "unexpected end" if eos?

      last = skip_class(@pos, BARE_KEY)
      if last > @pos
        error "unexpected identifier found: #{ @src.byteslice(@pos, last - @pos).dump }"
      else
        error "unexpected character found: #{ @src.byteslice(@pos, 1).dump }"
      end
    end

    def redefine_key_error(keys, dup_key)
      @pos = @keys_start_pos
      keys = (keys + [dup_key]).map {|key| Generator.escape_key(key) }.join(".")
      error "cannot redefine `#{ keys }`"
    end

    # helpers for scanning

    def eos?
      @pos >= @src.bytesize
    end

    # Returns the position of the first byte at or after pos that is not in the class.
    def skip_class(pos, klass)
      src = @src
      pos += 1 while BYTE_CLASS[src.getbyte(pos) || EOS] & klass != 0
      pos
    end

    # Reads the bytes of the class, and returns them as a String.
    def scan_class(klass)
      start = @pos
      @pos = skip_class(start, klass)
      @src.byteslice(start, @pos - start)
    end

    # Reads the body of a multiline string, in which TOML v1.1.0 allows a CR only before a LF.
    def scan_multiline(klass)
      src = @src
      start = pos = @pos
      while true
        pos = skip_class(pos, klass)
        break unless src.getbyte(pos) == 0x0d && src.getbyte(pos + 1) == 0x0a
        pos += 2
      end
      @pos = pos
      src.byteslice(start, pos - start)
    end

    # Skips the byte if it is at the current position.
    def skip_byte(byte)
      return false unless @src.getbyte(@pos) == byte
      @pos += 1
      true
    end

    def skip_tabs_and_spaces
      src = @src
      pos = @pos
      while (b = src.getbyte(pos)) == 0x20 || b == 0x09
        pos += 1
      end
      @pos = pos
    end

    # Skips "\n" or "\r\n".
    def skip_newline
      case @src.getbyte(@pos)
      when 0x0a
        @pos += 1
      when 0x0d
        return false unless @src.getbyte(@pos + 1) == 0x0a
        @pos += 2
      else
        return false
      end
      true
    end

    # Returns the end of a sequence of digits that may have a "_" between two digits,
    # or nil if pos is not at a digit.
    def skip_digits(pos, klass)
      src = @src
      return nil if BYTE_CLASS[src.getbyte(pos) || EOS] & klass == 0
      pos += 1
      while true
        b = src.getbyte(pos) || EOS
        if BYTE_CLASS[b] & klass != 0
          pos += 1
        elsif b == 0x5f && BYTE_CLASS[src.getbyte(pos + 1) || EOS] & klass != 0
          pos += 2
        else
          return pos
        end
      end
    end

    def two_digits?(pos)
      src = @src
      BYTE_CLASS[src.getbyte(pos) || EOS] & BYTE_CLASS[src.getbyte(pos + 1) || EOS] & DIGIT != 0
    end

    # Whether the keyword is at the current position and a word character does not follow it.
    # A non-ASCII character counts as a word character.
    def keyword?(pos, keyword)
      len = keyword.bytesize
      @src.byteslice(pos, len) == keyword && BYTE_CLASS[@src.getbyte(pos + len) || EOS] & WORD == 0
    end

    # helpers for parsing

    def skip_spaces
      src = @src
      pos = @pos
      while true
        case src.getbyte(pos)
        when 0x20, 0x09, 0x0a
          pos += 1
        when 0x0d
          break unless src.getbyte(pos + 1) == 0x0a
          pos += 2
        when 0x23
          last = skip_class(pos + 1, COMMENT)
          case src.getbyte(last)
          when 0x0a
            pos = last + 1
          when 0x0d
            break unless src.getbyte(last + 1) == 0x0a
            pos = last + 2
          else
            break
          end
        else
          break
        end
      end
      @pos = pos

      skip_comment if src.getbyte(pos) == 0x23
    end

    def skip_comment
      @pos = skip_class(@pos + 1, COMMENT)
      return if skip_newline || eos?

      unexpected_error
    end

    def skip_rest_of_line
      skip_tabs_and_spaces
      case
      when @src.getbyte(@pos) == 0x23 then skip_comment
      when skip_newline || eos?
      else
        unexpected_error
      end
    end

    # parsing for strings

    ESCAPE_CHARS = {
      0x62 => ?\b, 0x74 => ?\t, 0x6e => ?\n, 0x66 => ?\f, 0x72 => ?\r, 0x22 => ?", 0x5c => ?\\
    }.freeze

    # Reads the hexadecimal digits of an escape sequence, and returns the character,
    # or nil if the digits are fewer than len.
    def parse_escape_code(len)
      src = @src
      pos = @pos + 1
      code = 0
      len.times do
        b = src.getbyte(pos) || EOS
        return nil if BYTE_CLASS[b] & HEX_DIGIT == 0
        code = code * 16 + (b <= 0x39 ? b - 0x30 : (b | 0x20) - 0x57)
        pos += 1
      end
      @pos = pos
      begin
        code.chr("UTF-8")
      rescue RangeError
        error "invalid Unicode scalar value in string: U+%04X" % code
      end
    end

    def parse_escape_char
      if skip_byte(0x5c)
        b = @src.getbyte(@pos)
        if char = ESCAPE_CHARS[b]
          @pos += 1
          return char
        end
        char =
          case b
          when 0x75 then parse_escape_code(4)
          when 0x55 then parse_escape_code(8)
          when 0x78 then parse_escape_code(2) unless @toml_1_0
          when 0x65
            unless @toml_1_0
              @pos += 1
              ?\e
            end
          end
        return char if char

        unterminated_string_error if eos?
        error "invalid escape character in string: #{ @src.byteslice(@pos, 1).dump }"
      else
        unterminated_string_error if eos?
        error "invalid character in string: #{ @src.byteslice(@pos, 1).dump }"
      end
    end

    def parse_basic_string
      str = +""
      while true
        str << scan_class(BASIC)
        return str if skip_byte(0x22)
        str << parse_escape_char
      end
    end

    # Skips up to five delimiters, and returns the number of them.
    def skip_delimiters(delimiter)
      src = @src
      pos = @pos
      pos += 1 while pos - @pos < 5 && src.getbyte(pos) == delimiter
      count = pos - @pos
      @pos = pos
      count
    end

    # Skips a backslash at the end of a line and the whitespaces after it.
    def skip_line_ending_backslash
      src = @src
      return false unless src.getbyte(@pos) == 0x5c
      pos = @pos + 1
      while (b = src.getbyte(pos)) == 0x20 || b == 0x09
        pos += 1
      end
      case b
      when 0x0a
        pos += 1
      when 0x0d
        return false unless src.getbyte(pos + 1) == 0x0a
        pos += 2
      else
        return false
      end
      while true
        case src.getbyte(pos)
        when 0x20, 0x09, 0x0a
          pos += 1
        when 0x0d
          break unless src.getbyte(pos + 1) == 0x0a
          pos += 2
        else
          break
        end
      end
      @pos = pos
      true
    end

    def parse_multiline_basic_string
      # skip a newline
      skip_newline

      str = +""
      while true
        str << (@toml_1_0 ? scan_class(ML_BASIC_OR_CR) : scan_multiline(ML_BASIC))
        delimiter = skip_delimiters(0x22)
        if delimiter > 0
          str << "\"" * (delimiter % 3)
          return str if delimiter >= 3
          next
        end
        next if skip_line_ending_backslash
        str << parse_escape_char
      end
    end

    def parse_literal_string
      str = scan_class(LITERAL)
      return str if skip_byte(0x27)
      unterminated_string_error if eos?
      error "invalid character in string: #{ @src.byteslice(@pos, 1).dump }"
    end

    def parse_multiline_literal_string
      # skip a newline
      skip_newline

      str = +""
      while true
        str << (@toml_1_0 ? scan_class(ML_LITERAL_OR_CR) : scan_multiline(ML_LITERAL))
        delimiter = skip_delimiters(0x27)
        if delimiter > 0
          str << "'" * (delimiter % 3)
          return str if delimiter >= 3
          next
        end
        unterminated_string_error if eos?
        error "invalid character in string: #{ @src.byteslice(@pos, 1).dump }"
      end
    end

    # parsing for date/time

    # Returns the end of ":SS" or ":SS.fraction" at pos, or pos if there are no seconds.
    def skip_seconds(pos)
      src = @src
      return pos unless src.getbyte(pos) == 0x3a && two_digits?(pos + 1)
      pos += 3
      if src.getbyte(pos) == 0x2e && BYTE_CLASS[src.getbyte(pos + 1) || EOS] & DIGIT != 0
        pos = skip_class(pos + 2, DIGIT)
      end
      pos
    end

    # Reads "YYYY-MM-DD", which a time and a time offset may follow.
    # Returns nil if the current position is not at a date.
    def parse_datetime
      src = @src
      start = @pos
      return nil unless two_digits?(start) && two_digits?(start + 2) && src.getbyte(start + 4) == 0x2d &&
        two_digits?(start + 5) && src.getbyte(start + 7) == 0x2d && two_digits?(start + 8)

      pos = start + 10
      time_start = nil
      b = src.getbyte(pos)
      if (b == 0x74 || b == 0x54 || b == 0x20) && two_digits?(pos + 1) && src.getbyte(pos + 3) == 0x3a && two_digits?(pos + 4)
        time_start = pos + 1
        sec_start = pos + 7
        pos = sec_end = skip_seconds(pos + 6)
        case src.getbyte(pos)
        when 0x7a, 0x5a
          zone = "Z"
          pos += 1
        when 0x2b, 0x2d
          if two_digits?(pos + 1) && src.getbyte(pos + 3) == 0x3a && two_digits?(pos + 4)
            zone = src.byteslice(pos, 6)
            pos += 6
          end
        end
      end
      @pos = pos

      begin
        date = LocalDate.new(src.byteslice(start, 4), src.byteslice(start + 5, 2), src.byteslice(start + 8, 2))
        return date unless time_start
        sec = src.byteslice(sec_start, sec_end - sec_start) if sec_end > sec_start
        time = LocalTime.new(src.byteslice(time_start, 2), src.byteslice(time_start + 3, 2), sec || @omitted_seconds || error("seconds field is required"))
        datetime = LocalDateTime.new(date, time)
        datetime = datetime.to_time(zone) if zone
        datetime
      rescue ArgumentError
        @pos = start
        error "failed to parse date or datetime \"#{ src.byteslice(start, pos - start) }\""
      end
    end

    # Reads "HH:MM", which seconds may follow.
    # Returns nil if the current position is not at a time.
    def parse_time
      src = @src
      start = @pos
      return nil unless two_digits?(start) && src.getbyte(start + 2) == 0x3a && two_digits?(start + 3)

      pos = @pos = skip_seconds(start + 5)
      begin
        sec = src.byteslice(start + 6, pos - start - 6) if pos > start + 5
        LocalTime.new(src.byteslice(start, 2), src.byteslice(start + 3, 2), sec || @omitted_seconds || error("seconds field is required"))
      rescue ArgumentError
        @pos = start
        error "failed to parse time \"#{ src.byteslice(start, pos - start) }\""
      end
    end

    # parsing for numbers

    # Reads an integer with the prefix "0x", "0o" or "0b".
    # Returns nil if the current position is not at one.
    def parse_prefixed_integer
      src = @src
      return nil unless src.getbyte(@pos) == 0x30
      klass =
        case src.getbyte(@pos + 1)
        when 0x78 then HEX_DIGIT
        when 0x6f then OCT_DIGIT
        when 0x62 then BIN_DIGIT
        else return nil
        end
      last = skip_digits(@pos + 2, klass)
      return nil unless last

      val = src.byteslice(@pos, last - @pos)
      @pos = last
      Integer(val)
    end

    # Reads a decimal integer or a float.
    # Returns nil if the current position is not at one.
    def parse_decimal
      src = @src
      start = pos = @pos
      b = src.getbyte(pos)
      if b == 0x2b || b == 0x2d
        pos += 1
        b = src.getbyte(pos)
      end
      if b == 0x30
        pos += 1
      elsif b && 0x31 <= b && b <= 0x39
        pos = skip_digits(pos, DIGIT)
      else
        return nil
      end

      float = false
      if src.getbyte(pos) == 0x2e && (last = skip_digits(pos + 1, DIGIT))
        float = true
        pos = last
      end
      b = src.getbyte(pos)
      if b == 0x45 || b == 0x65
        b = src.getbyte(pos + 1)
        last = skip_digits(b == 0x2b || b == 0x2d ? pos + 2 : pos + 1, DIGIT)
        if last
          float = true
          pos = last
        end
      end

      val = src.byteslice(start, pos - start)
      @pos = pos
      float ? Float(val) : Integer(val)
    end

    # Reads "inf" or "nan", which may follow a sign.
    # Returns nil if the current position is not at one.
    def parse_inf_or_nan
      b = @src.getbyte(@pos)
      pos = b == 0x2b || b == 0x2d ? @pos + 1 : @pos
      if keyword?(pos, "inf")
        @pos = pos + 3
        b == 0x2d ? -Float::INFINITY : Float::INFINITY
      elsif keyword?(pos, "nan")
        @pos = pos + 3
        Float::NAN
      end
    end

    # parsing for inline array/table

    def parse_array
      ary = []
      while true
        skip_spaces
        break if skip_byte(0x5d)
        ary << parse_value
        skip_spaces
        next if skip_byte(0x2c)
        break if skip_byte(0x5d)
        unexpected_error
      end
      ary
    end

    def skip_inline_table_spaces
      if @allow_newline_in_inline_table
        skip_spaces
      else
        skip_tabs_and_spaces
      end
    end

    def parse_inline_table
      skip_inline_table_spaces
      if skip_byte(0x7d)
        {}
      else
        tmp_node = Node.new(1, nil)
        while true
          @keys_start_pos = @pos
          keys = parse_keys
          skip_inline_table_spaces
          unexpected_error unless skip_byte(0x3d)
          skip_inline_table_spaces
          define_value(tmp_node, keys)
          skip_inline_table_spaces
          skip_inline_table_spaces if comma_seen = skip_byte(0x2c)
          break if (@allow_newline_in_inline_table || !comma_seen) && skip_byte(0x7d)
          unexpected_error unless comma_seen
        end
        tmp_node.table
      end
    end

    # parsing key and value

    def parse_keys
      keys = []
      while true
        case @src.getbyte(@pos)
        when 0x22
          @pos += 1
          key = parse_basic_string
        when 0x27
          @pos += 1
          key = parse_literal_string
        else
          key = scan_class(BARE_KEY)
          unexpected_error if key.empty?
        end

        key = key.to_sym if @symbolize_names

        keys << key

        skip_tabs_and_spaces
        return keys unless skip_byte(0x2e)
        skip_tabs_and_spaces
      end
    end

    def parse_value
      src = @src
      case src.getbyte(@pos)
      when 0x22
        if src.getbyte(@pos + 1) == 0x22 && src.getbyte(@pos + 2) == 0x22
          @pos += 3
          parse_multiline_basic_string
        else
          @pos += 1
          parse_basic_string
        end
      when 0x27
        if src.getbyte(@pos + 1) == 0x27 && src.getbyte(@pos + 2) == 0x27
          @pos += 3
          parse_multiline_literal_string
        else
          @pos += 1
          parse_literal_string
        end
      when 0x30..0x39
        val = parse_datetime
        val = parse_time if val.nil?
        val = parse_prefixed_integer if val.nil?
        val.nil? ? parse_decimal : val
      when 0x2b, 0x2d
        val = parse_decimal
        val = parse_inf_or_nan if val.nil?
        val.nil? ? unexpected_error : val
      when 0x74
        unexpected_error unless keyword?(@pos, "true")
        @pos += 4
        true
      when 0x66
        unexpected_error unless keyword?(@pos, "false")
        @pos += 5
        false
      when 0x5b
        @pos += 1
        parse_array
      when 0x7b
        @pos += 1
        parse_inline_table
      when 0x69, 0x6e
        val = parse_inf_or_nan
        val.nil? ? unexpected_error : val
      else
        unexpected_error
      end
    end

    # object builder

    class Node # :nodoc:
      # This is an internal data structure to create a Ruby object from TOML.
      # A node corresponds to a table in TOML.
      #
      # There are five node types:
      #
      # 1. declared
      #
      #   Declared as a table by a dotted-key header, but not defined yet.
      #   This type may be changed to "1. defined_by_header".
      #
      #   Example 1: "a" and "a.b" of "[a.b.c]"
      #   Example 2: "a" and "a.b" of "[[a.b.c]]".
      #
      # 2. defined_by_header
      #
      #   Defined as a table by a header. This type is final.
      #
      #   Example: "a.b.c" of "[a.b.c]"
      #
      # 3. defined_by_dot
      #
      #   Defined as a table by a dotted-key value definition.
      #   This type is final.
      #
      #   Example: "a" and "a.b" of "a.b.c = val"
      #
      #   Note: we need to distinguish between defined_by_header and
      #   defined_by_dot because defined_by_dot can modify a table of
      #   defined_by_dot:
      #
      #       a.b.c=1  # define "a.b" as defined_by_dot
      #       a.b.d=2  # able to modify "a.b" (add "d" to "a.b")
      #
      #   but cannot modify a table of defined_by_header:
      #
      #       [a.b]    # define "a.b" as defined_by_header
      #       c=1
      #       [a]
      #       b.d=2    # unable to modify "a.b"
      #
      # 4. defined_as_array
      #
      #   Defined as an array of tables. This type is final, but this node
      #   may be replaced with a new element of the array. A node has a
      #   reference to the last table in the array.
      #
      #   Example: "a.b.c" of "[[a.b.c]]"
      #
      # 5. defined_as_value
      #
      #   Defined as a value. This type is final.
      #
      #   Example: "a.b.c" of "a.b.c = val"
      def initialize(type, parent)
        @type = type
        @children = {}
        @table = {}
        @parent = parent
      end

      attr_accessor :type
      attr_reader :children, :table

      Terminal = Node.new(:defined_as_value, nil)

      def path
        return [] unless @parent
        key, = @parent.children.find {|key, child| child == self }
        @parent.path + [key]
      end
    end

    def extend_node(node, key, type)
       new_node = Node.new(type, node)
       node.table[key] = new_node.table
       node.children[key] = new_node
    end

    # handle "a.b" part of "[a.b.c]" or "[[a.b.c]]"
    def declare_tables(keys)
      node = @root_node
      keys.each_with_index do |key, i|
        child_node = node.children[key]
        if child_node
          node = child_node
          redefine_key_error(keys[0, i], key) if node.type == :defined_as_value
        else
          node = extend_node(node, key, :declared)
        end
      end
      node
    end

    # handle "a.b.c" part of "[a.b.c]"
    def define_table(node, key)
      child_node = node.children[key]
      if child_node
        redefine_key_error(node.path, key) if child_node.type != :declared
        child_node.type = :defined_by_header
        child_node
      else
        extend_node(node, key, :defined_by_header)
      end
    end

    # handle "a.b.c" part of "[[a.b.c]]"
    def define_array(node, key)
      new_node = Node.new(:defined_as_array, node)
      child_node = node.children[key]
      if child_node
        redefine_key_error(node.path, key) if child_node.type != :defined_as_array
        node.table[key] << new_node.table
      else
        node.table[key] = [new_node.table]
      end
      node.children[key] = new_node
    end

    # handle "a.b.c = val"
    def define_value(node, keys)
      if keys.size >= 2
        *keys, last_key = keys
        keys.each_with_index do |key, i|
          child_node = node.children[key]
          if child_node
            redefine_key_error(node.path, key) if child_node.type != :defined_by_dot
            node = child_node
          else
            node = extend_node(node, key, :defined_by_dot)
          end
        end
      else
        last_key = keys.first
      end
      redefine_key_error(node.path, last_key) if node.children[last_key]
      node.table[last_key] = parse_value
      node.children[last_key] = Node::Terminal
    end

    def parse_toml
      while true
        skip_spaces

        break if eos?

        if skip_byte(0x5b)
          if skip_byte(0x5b)
            @keys_start_pos = @pos - 2
            skip_tabs_and_spaces
            *keys, last_key = parse_keys
            unexpected_error unless @src.getbyte(@pos) == 0x5d && @src.getbyte(@pos + 1) == 0x5d
            @pos += 2
            skip_rest_of_line
            @topic_node = define_array(declare_tables(keys), last_key)
          else
            @keys_start_pos = @pos - 1
            skip_tabs_and_spaces
            *keys, last_key = parse_keys
            unexpected_error unless skip_byte(0x5d)
            skip_rest_of_line
            @topic_node = define_table(declare_tables(keys), last_key)
          end
        else
          @keys_start_pos = @pos
          keys = parse_keys
          unexpected_error unless skip_byte(0x3d)
          skip_tabs_and_spaces
          define_value(@topic_node, keys)
          skip_rest_of_line
        end
      end

      @root_node.table
    end
  end

  class Generator # :nodoc:
    def initialize(obj, out, sort_keys: false, use_literal_string: false, use_multiline_string: false, use_dot: false)
      @obj = obj.to_hash
      @out = out
      @first_output = true

      @sort_keys = sort_keys
      @use_literal_string = use_literal_string
      @use_multiline_string = use_multiline_string
      @use_dot = use_dot
    end

    def generate
      generate_hash(@obj, "", false)
      @out
    end

    def self.escape_key(key)
      new({}, "").send(:escape_key, key)
    end

    def self.escape_basic_string(str)
      str = str.gsub(/["\\\x00-\x08\x0a-\x1f\x7f]/) do
        c = ESCAPE_CHARS[$&]
        c ? "\\" + c : "\\u%04x" % $&.ord
      end
      "\"#{ str }\""
    end

    private

    def escape_key(key)
      key = key.to_s
      if key =~ /\A[A-Za-z0-9_\-]+\z/
        key
      else
        escape_string(key)
      end
    end

    ESCAPE_CHARS = {
      ?\b => ?b, ?\t => ?t, ?\n => ?n, ?\f => ?f, ?\r => ?r, ?" => ?", ?\\ => ?\\
    }

    def escape_multiline_string(str)
      if @use_literal_string && str =~ /\A'{0,2}(?:[^\x00-\x08\x0b\x0c\x0e-\x1f\x7f']+(?:''?|\z))*\z/
        "'''\n#{ str }'''"
      else
        str = str.gsub(/(""")|([\\\x00-\x08\x0b\x0c\x0e-\x1f\x7f])/) do
          $1 ? '\\"""' : "\\u%04x" % $2.ord
        end
        "\"\"\"\n#{ str }\"\"\""
      end
    end

    def escape_string(str)
      if @use_literal_string && str =~ /\A[^\x00-\x08\x0a-\x1f\x7f']*\z/
        "'#{ str }'"
      else
        Generator.escape_basic_string(str)
      end
    end

    def generate_hash(hash, path, array_type)
      values = []
      children = []
      dup_check = {}

      hash.each do |key, val|
        k = key.to_s
        if dup_check[k]
          raise ArgumentError, "duplicated key: %p and %p" % [dup_check[k], key]
        end
        dup_check[k] = key

        k = escape_key(k)

        tbl = Hash.try_convert(val)
        if tbl
          k2, val = dot_usable(tbl) if @use_dot
          if k2
            values << [k + "." + k2, val]
          else
            children << [:table, k, tbl]
          end
        else
          ary = Array.try_convert(val)
          ary = ary&.map do |v|
            v = Hash.try_convert(v)
            break unless v
            v
          end
          if ary && !ary.empty?
            children << [:array, k, ary]
          else
            values << [k, val]
          end
        end
      end

      if !path.empty? && (!values.empty? || hash.empty?) || array_type
        @out << "\n" unless @first_output
        if array_type
          @out << "[[" << path << "]]\n"
        else
          @out << "[" << path << "]\n"
        end
        @first_output = false
      end

      unless values.empty?
        values = values.sort if @sort_keys
        values.each do |key, val|
          @out << key << " = "
          generate_value(val)
          @out << "\n"
        end
        @first_output = false
      end

      unless children.empty?
        children = children.sort if @sort_keys
        children.each do |type, key, val|
          path2 = path.empty? ? key : path + "." + key
          if type == :table
            generate_hash(val, path2, false)
          else
            val.each do |hash|
              generate_hash(hash, path2, true)
            end
          end
        end
      end
    end

    def dot_usable(tbl)
      return nil if tbl.size != 1
      key, val = tbl.first
      case val
      when Integer, true, false, Float, Time, String
        [escape_key(key), val]
      when Hash
        path, val = dot_usable(val)
        if path
          [escape_key(key) + "." + path, val]
        else
          nil
        end
      else
        nil
      end
    end

    def generate_value(val)
      case val
      when Integer, true, false
        @out << val.to_s
      when Float
        case
        when val.infinite?
          @out << (val > 0 ? "inf" : "-inf")
        when val.nan?
          @out << "nan"
        else
          @out << val.to_s
        end
      when Time
        @out << val.strftime("%Y-%m-%dT%H:%M:%S")
        @out << val.strftime(".%N") if val != val.floor
        @out << (val.utc? ? "Z" : val.strftime("%:z"))
      when String
        if @use_multiline_string && val.include?("\n")
          @out << escape_multiline_string(val)
        else
          @out << escape_string(val)
        end
      when Array
        @out << "["
        first = true
        val.each do |v|
          @out << ", " unless first
          generate_value(v)
          first = false
        end
        @out << "]"
      when Hash
        if val.empty?
          @out << "{}"
        else
          @out << "{ "
          first = true
          val.each do |k, v|
            @out << ", " unless first
            @out << escape_key(k) << " = "
            generate_value(v)
            first = false
          end
          @out << " }"
        end
      else
        @out << val.to_inline_toml
      end
    end
  end
end
