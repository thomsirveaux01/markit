(*!
 * cmarkutil.pas — char / string / UTF-8 / case-folding helpers for the
 * CommonMark parser core. Split out of cmark.pas so the DOS large-model
 * (far data) build keeps every code segment under the 16-bit 64KB limit.
 * Self-contained: no cmark types, SysUtils-free.
 *!*)
{$mode objfpc}{$H+}
unit cmarkutil;

interface

function IsBlankChar(c: Char): Boolean;
function IsPunct(c: Char): Boolean;
function IsDigit(c: Char): Boolean;
function IsAlpha(c: Char): Boolean;
function IndentFrom(const S: string; SC: Integer): Integer;
function StripCols(const S: string; SC, N: Integer): string;
function StripSpacesUpTo(const S: string; N: Integer): string;
function TrimRight(const S: string): string;
function TrimLeft(const S: string): string;
function TrimStr(const S: string): string;
function IsBlankLine(const S: string): Boolean;
function IntToStrLocal(v: LongInt): string;
function IsHexDigit(c: Char): Boolean;
function IsAlnum(c: Char): Boolean;
function HexVal(c: Char): Integer;
function ValidCodePoint(code: LongInt): Boolean;
function CodePointToUtf8(code: LongInt): string;
function DecodeUtf8Char(const S: string; pos: Integer; out code: LongInt;
  out len: Integer): Boolean;
{ Pointer+length twin of DecodeUtf8Char, for callers that do not keep the text
  in a managed `string`. The string version is a thin wrapper over this one, so
  there is exactly one body. `base` may be Nil when n = 0: every access is
  guarded by `pos <= n`. }
function DecodeUtf8CharP(base: PChar; n, pos: Integer; out code: LongInt;
  out len: Integer): Boolean;
function CaseFold(const S: string): string;
function NormalizeLabel(const S: string): string;
function IsSpaceCP(cp: LongInt): Boolean;
{ cp MUST stay LongInt. It was `Integer`, which on i8086 is 16-bit signed, and
  the compiler then proved every range above 32,767 unreachable and deleted it -
  see the header of core/punctsym.inc. tests/punct_test.pas is the guard. }
function IsPunctOrSymbolCP(cp: LongInt): Boolean;

implementation

{ UAX#15 full case-folding table (cmark 0.31.2 src/case_fold.inc). } 
{$I casefold.inc}

{ ===================== char / string helpers ===================== }

{ IsSpace was REMOVED 2026-12-02, together with its only caller
  TInlineParser.IsSpaceAt: neither was reachable from anywhere. It carried a
  defect (it counted #146 as whitespace and omitted FF), which is why it looked
  like a live bug - but the whitespace test the engine actually uses is
  TInlineParser.IsSpaceCh, and that one is correct. Leaving a near-miss
  duplicate of a live predicate in the unit is a trap: the next reader greps for
  "is this space?", finds this one, and believes it. If a byte-level blank test
  is ever needed again, write it as the twin of IsSpaceCP, not of IsSpaceCh -
  they are NOT the same set (cmark_utf8proc_is_space = Zs + LF + CR + TAB + FF,
  with no VT; IsSpaceCh additionally skips VT because it is a scanner). }

function IsBlankChar(c: Char): Boolean;
begin
  Result := (c = ' ') or (c = #9);
end;

function IsPunct(c: Char): Boolean;
var
  b: Byte;
begin
  { Full ASCII punctuation set (CommonMark's set is a Unicode superset; the
    high-byte range is a known v1 simplification). Ranges:
    21-2F !"#$%&'()*+,-./  3A-3F :;<=>?  40 @  5B-60 [backslash]^_`  7B-7E openbrace|closebrace }
  { The two brace characters are spelled out in words on purpose. A literal
    open-brace inside a brace-delimited comment opens comment level 2, which
    makes the compiler warn, and this file must stay warning-free: the i8086
    build log is the instrument that FOUND the 16-bit-parameter bug in
    punctsym.inc, so a clean log is a working diagnostic. }
  b := Ord(c);
  Result := (b in [$21..$2F]) or (b in [$3A..$3F]) or (b = $40) or
            (b in [$5B..$60]) or (b in [$7B..$7E]);
end;

{ Unicode whitespace + P/S category (cmark 0.31.2 utf8.c), for emphasis. }
{$I punctsym.inc}

function IsDigit(c: Char): Boolean;
begin
  Result := c in ['0'..'9'];
end;

function IsAlpha(c: Char): Boolean;
begin
  Result := (c in ['a'..'z','A'..'Z']);
end;

{ Columns of leading whitespace in S, where S starts at absolute column SC
  (tabs expand to the next tab stop of 4 from the absolute column). } 
function IndentFrom(const S: string; SC: Integer): Integer;
var
  i, c: Integer;
begin
  c := SC - 1; i := 1;
  while i <= Length(S) do
  begin
    if S[i] = ' ' then Inc(c)
    else if S[i] = #9 then c := ((c div 4) + 1) * 4
    else Break;
    Inc(i);
  end;
  Result := c - (SC - 1);
end;

{ Strip exactly N columns of leading whitespace from S (S starts at absolute
  column SC). A tab that straddles the strip boundary is replaced by the
  spaces it would occupy after the boundary. Requires IndentFrom(S, SC) >= N. } 
function StripCols(const S: string; SC, N: Integer): string;
var
  i, c, tabEnd, boundary: Integer;
begin
  if N <= 0 then Exit(S);
  boundary := (SC - 1) + N;
  i := 1; c := SC - 1;
  while i <= Length(S) do
  begin
    if c >= boundary then
    begin
      Result := Copy(S, i, Length(S) - i + 1);
      Exit;
    end;
    if S[i] = #9 then
    begin
      tabEnd := ((c div 4) + 1) * 4;
      if tabEnd <= boundary then
      begin
        c := tabEnd;
        Inc(i);
      end
      else
      begin
        Result := StringOfChar(' ', tabEnd - boundary) +
                 Copy(S, i + 1, Length(S) - i);
        Exit;
      end;
    end
    else
    begin
      Inc(c);
      Inc(i);
    end;
  end;
  Result := '';
end;

{ Strip up to N leading SPACES (tabs do not count) from S. } 
function StripSpacesUpTo(const S: string; N: Integer): string;
var
  i, cnt: Integer;
begin
  i := 1; cnt := 0;
  while (i <= Length(S)) and (S[i] = ' ') and (cnt < N) do begin Inc(i); Inc(cnt); end;
  Result := Copy(S, i, Length(S) - i + 1);
end;

function TrimRight(const S: string): string;
var
  i: Integer;
begin
  i := Length(S);
  while (i > 0) and IsBlankChar(S[i]) do Dec(i);
  Result := Copy(S, 1, i);
end;

function TrimLeft(const S: string): string;
var
  i: Integer;
begin
  i := 1;
  while (i <= Length(S)) and IsBlankChar(S[i]) do Inc(i);
  if i > Length(S) then Result := '' else Result := Copy(S, i, Length(S) - i + 1);
end;

function TrimStr(const S: string): string;
begin
  Result := TrimRight(TrimLeft(S));
end;

function IsBlankLine(const S: string): Boolean;
var
  i: Integer;
begin
  for i := 1 to Length(S) do
    if not IsBlankChar(S[i]) then Exit(False);
  Result := True;
end;

{ The digits are generated LEAST significant first, so they go into a fixed
  buffer and are then copied out once, reversed, into an exactly-sized result.
  The previous version built the answer with `Result := Result + buf[i]` per
  digit - one reallocation and one full re-copy for every digit, plus a
  separate allocation for the sign. One allocation now. }
function IntToStrLocal(v: LongInt): string;
var
  buf: array[0..20] of Char;
  i, n, k: Integer;
  neg: Boolean;
begin
  if v = 0 then Exit('0');
  neg := v < 0;
  if neg then v := -v;
  i := 0;
  while v > 0 do
  begin
    buf[i] := Char(Ord('0') + (v mod 10));
    v := v div 10;
    Inc(i);
  end;
  n := i;
  if neg then Inc(n);
  SetLength(Result, n);
  k := 1;
  if neg then
  begin
    Result[1] := '-';
    k := 2;
  end;
  while i > 0 do
  begin
    Dec(i);
    Result[k] := buf[i];
    Inc(k);
  end;
end;

function IsHexDigit(c: Char): Boolean;
begin
  Result := (c in ['0'..'9','a'..'f','A'..'F']);
end;

function IsAlnum(c: Char): Boolean;
begin
  Result := (c in ['0'..'9','a'..'z','A'..'Z']);
end;

function HexVal(c: Char): Integer;
begin
  if (c >= '0') and (c <= '9') then Result := Ord(c) - Ord('0')
  else if (c >= 'a') and (c <= 'f') then Result := Ord(c) - Ord('a') + 10
  else if (c >= 'A') and (c <= 'F') then Result := Ord(c) - Ord('A') + 10
  else Result := 0;
end;

{ True if code is a valid Unicode code point (0..U+10FFFF, not a surrogate). } 
function ValidCodePoint(code: LongInt): Boolean;
begin
  Result := (code >= 0) and (code <= $10FFFF) and
            not ((code >= $D800) and (code <= $DFFF));
end;

{ Encode a Unicode code point as UTF-8 bytes in a (byte) string.
  The sequence length is decided FIRST, so the result is allocated once at its
  final size and every byte is written in place. The previous version grew it by
  one byte at a time (`s := s + AnsiChar(...)`), which meant one reallocation and
  one re-copy per byte - up to four of each for a single character, in the
  middle of entity and escape handling. }
function CodePointToUtf8(code: LongInt): string;
var
  n: Integer;
begin
  if code < 128 then n := 1
  else if code < 2048 then n := 2
  else if code < 65536 then n := 3
  else n := 4;
  SetLength(Result, n);
  case n of
    1: Result[1] := AnsiChar(code);
    2:
      begin
        Result[1] := AnsiChar($C0 + (code shr 6));
        Result[2] := AnsiChar($80 + (code and $3F));
      end;
    3:
      begin
        Result[1] := AnsiChar($E0 + (code shr 12));
        Result[2] := AnsiChar($80 + ((code shr 6) and $3F));
        Result[3] := AnsiChar($80 + (code and $3F));
      end;
  else
      Result[1] := AnsiChar($F0 + (code shr 18));
      Result[2] := AnsiChar($80 + ((code shr 12) and $3F));
      Result[3] := AnsiChar($80 + ((code shr 6) and $3F));
      Result[4] := AnsiChar($80 + (code and $3F));
  end;
end;

{ Decode one UTF-8 character at S[pos]; sets code and len (bytes consumed).
  On an invalid sequence, consumes one byte and returns it as the code.
  ⚠ THE CAST MUST BE INSIDE, NOT OUTSIDE, THE SHIFT. `LongInt((b and $0F) shl 12)`
  shifts in the operand's own type - 16 bits on i8086 - and only converts the
  damage afterwards, so `8 shl 12` sign-extends to $FFFF8000 and `7 shl 18` is
  simply shifted out of existence (always 0). That decoded every code point at or
  above U+8000 wrong on the target and turned astral characters into unrelated
  ones, while staying perfectly correct on a 32-bit host, which is why 652/652
  never caught it. `LongInt(b and $0F) shl 12` widens FIRST and is correct on
  both. Same idiom the DOS clock reader already uses (dos/markit.pas). }
function DecodeUtf8CharP(base: PChar; n, pos: Integer; out code: LongInt;
  out len: Integer): Boolean;
var
  b: Byte;
begin
  Result := False;
  if pos > n then Exit(False);
  b := Ord(base[pos - 1]);
  if b < $80 then
  begin
    code := b; len := 1; Result := True; Exit;
  end;
  if (b >= $C0) and (b < $E0) then
  begin
    if (pos + 1 > n) or ((Ord(base[pos]) and $C0) <> $80) then
    begin code := b; len := 1; Result := True; Exit; end;
    code := (LongInt(b and $1F) shl 6) or LongInt(Ord(base[pos]) and $3F);
    len := 2; Result := True; Exit;
  end;
  if (b >= $E0) and (b < $F0) then
  begin
    if (pos + 2 > n) or ((Ord(base[pos]) and $C0) <> $80) or
       ((Ord(base[pos + 1]) and $C0) <> $80) then
    begin code := b; len := 1; Result := True; Exit; end;
    code := (LongInt(b and $0F) shl 12) or (LongInt(Ord(base[pos]) and $3F) shl 6) or
            LongInt(Ord(base[pos + 1]) and $3F);
    len := 3; Result := True; Exit;
  end;
  if (b >= $F0) and (b < $F8) then
  begin
    if (pos + 3 > n) or ((Ord(base[pos]) and $C0) <> $80) or
       ((Ord(base[pos + 1]) and $C0) <> $80) or ((Ord(base[pos + 2]) and $C0) <> $80) then
    begin code := b; len := 1; Result := True; Exit; end;
    code := (LongInt(b and $07) shl 18) or (LongInt(Ord(base[pos]) and $3F) shl 12) or
            (LongInt(Ord(base[pos + 1]) and $3F) shl 6) or LongInt(Ord(base[pos + 2]) and $3F);
    len := 4; Result := True; Exit;
  end;
  { invalid leading byte: consume one byte } 
  code := b; len := 1; Result := True;
end;

{ Thin wrapper: one body, two shapes. }
function DecodeUtf8Char(const S: string; pos: Integer; out code: LongInt;
  out len: Integer): Boolean;
begin
  Result := DecodeUtf8CharP(PChar(S), Length(S), pos, code, len);
end;

{ UAX#15 full case folding (cmark_utf8proc_case_fold). ASCII A-Z fold to a-z;
  code points >= U+20000 copy through; the rest are looked up in the range
  table (CFStart/CFInfo/CFRepl - see casefold.inc, and the header of
  tools/gen_casefold.py for what each bit of CFInfo means and why the records
  are LongWord). The covered sets of the records are disjoint and CFStart is
  sorted, so the ONLY record that can contain a code point is the last one that
  starts at or below it - one binary search, then a range test. } 
function CaseFold(const S: string): string;
var
  i, len, lo, hi, mid, hit, n, r: Integer;
  code: LongInt;
  key, dist: LongWord;
  info: LongWord;
  folded: Boolean;
begin
  Result := '';
  i := 1;
  while i <= Length(S) do
  begin
    if not DecodeUtf8Char(S, i, code, len) then
    begin
      Result := Result + S[i];
      Inc(i);
      Continue;
    end;
    if (code >= Ord('A')) and (code <= Ord('Z')) then
    begin
      Result := Result + Char(Ord('a') + (code - Ord('A')));
    end
    else if code >= $20000 then
    begin
      Result := Result + Copy(S, i, len);
    end
    else
    begin
      key := LongWord(code);
      lo := 0; hi := CFRecCount - 1; hit := -1;
      while lo <= hi do
      begin
        mid := (lo + hi) div 2;
        if CFStart[mid] <= key then
        begin
          hit := mid;
          lo := mid + 1;
        end
        else
          hi := mid - 1;
      end;
      folded := False;
      if hit >= 0 then
      begin
        info := CFInfo[hit];
        dist := key - CFStart[hit];
        if (info and $80000000) <> 0 then
        begin
          { exception: covers exactly its own code point, replacement in CFRepl }
          if dist = 0 then
          begin
            n := Integer((info shr 24) and $F);
            for r := 0 to n - 1 do
              Result := Result + AnsiChar(CFRepl[Integer(info and $FFFFFF) + r]);
            folded := True;
          end;
        end
        else
        begin
          { run: start + stride*k for k < count, each folding to cp + delta }
          if (info and $200) <> 0 then        { stride 2 }
          begin
            if (dist and 1) = 0 then
            begin
              dist := dist shr 1;
              if dist < LongWord((info and $1FF) + 1) then folded := True;
            end;
          end
          else if dist < LongWord((info and $1FF) + 1) then folded := True;
          if folded then
            Result := Result +
              CodePointToUtf8(code + (LongInt((info shr 10) and $1FFFF) - 65536));
        end;
      end;
      if not folded then
        Result := Result + Copy(S, i, len);
    end;
    Inc(i, len);
  end;
end;

{ Normalize a link-reference label the way cmark does (normalize_reference):
  case fold, trim, collapse internal whitespace runs to a single space.
  Returns '' if the label is empty or all whitespace. } 
function NormalizeLabel(const S: string): string;
var
  i, w: Integer;
  folded: string;
  lastSpace: Boolean;
  function IsWS(c: Char): Boolean;
  begin
    Result := c in [' ', #9, #10, #11, #12, #13];
  end;
begin
  folded := CaseFold(S);
  i := 1;
  while (i <= Length(folded)) and IsWS(folded[i]) do Inc(i);
  Result := Copy(folded, i, Length(folded) - i + 1);
  i := Length(Result);
  while (i > 0) and IsWS(Result[i]) do Dec(i);
  SetLength(Result, i);
  lastSpace := False;
  w := 0;
  for i := 1 to Length(Result) do
  begin
    if IsWS(Result[i]) then
    begin
      if not lastSpace then
      begin
        Inc(w);
        Result[w] := ' ';
        lastSpace := True;
      end;
    end
    else
    begin
      Inc(w);
      Result[w] := Result[i];
      lastSpace := False;
    end;
  end;
  SetLength(Result, w);
end;
end.
