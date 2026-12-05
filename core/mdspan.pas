unit mdspan;
{ Shared display-only Markdown inline-span scanner (F2 Phase 3). Built to F3's
  spec (docs/features-0.9.md, "Where the span information comes from") so both
  spellcheck (F2) and syntax highlighting (F3) consume the same scanner.
  Walks ONE logical line of UTF-8 bytes -- read-only, the document is never
  touched -- and emits (start, end, role) spans for the constructs worth
  special-casing. Gaps between spans are plain text (rsText). Tolerant of
  broken / unmatched / mid-typing markup: an unmatched delimiter stays text and
  is never a fault; a spec-conformant parser is the wrong tool for a line the
  user is still typing. Fenced-code state (the one cross-line concern) is
  carried by the caller in TFenceState. Offsets are BYTE offsets into the line.
  F2 skips rsMarker, rsCode, rsFence, rsLinkDest, rsAutolink, rsUrl, rsHtml; it
  checks everything else (text, heading, strong, emph, link text). }
{$mode objfpc}{$H+}

interface

type
  TSpanRole = (rsText, rsMarker, rsCode, rsFence, rsHeading, rsStrong,
               rsEmph, rsLinkText, rsLinkDest, rsAutolink, rsUrl, rsHtml);

  TFenceState = record
    InFence: Boolean;
    FenceChar: Char;
    FenceLen: Byte;
  end;

  TSpan = record
    Start: Word;   { 0-based byte offset }
    Finish: Word;  { exclusive }
    Role: TSpanRole;
  end;

  PSpan = ^TSpan;

{ Scan one logical line. ALine is read-only UTF-8 (ALen bytes). AFence carries
  fenced-code state in and out. Non-text spans are written into ASpan (capacity
  ASpanCap); returns the count written. Size ASpanCap for the line: a visible
  line of ~120 bytes needs well under 64 spans. }
function MdScanLine(const ALine: PChar; ALen: Integer;
  var AFence: TFenceState; ASpan: PSpan; ASpanCap: Integer): Integer;

implementation

procedure EmitSpan(ASpan: PSpan; var AN: Integer; ASpanCap, s, e: Integer;
  r: TSpanRole);
begin
  if (AN < ASpanCap) and (e > s) then
  begin
    ASpan[AN].Start := Word(s);
    ASpan[AN].Finish := Word(e);
    ASpan[AN].Role := r;
    Inc(AN);
  end;
end;

function IsAlpha(c: Char): Boolean;
begin
  Result := ((c >= 'A') and (c <= 'Z')) or ((c >= 'a') and (c <= 'z'));
end;

{ A bare URL may not START here if the previous byte glues it to a word: alnum
  or . - _ (so "xwww." is not a URL). }
function UrlBoundaryPrev(c: Char): Boolean;
begin
  Result := IsAlpha(c) or ((c >= '0') and (c <= '9')) or (c in ['.', '-', '_']);
end;

function StartsWith(const ALine: PChar; ALen, pos: Integer;
  const Prefix: string): Boolean;
var
  i: Integer;
begin
  Result := (ALen - pos) >= Length(Prefix);
  if not Result then Exit;
  for i := 1 to Length(Prefix) do
    if ALine[pos + i - 1] <> Prefix[i] then
    begin
      Result := False;
      Exit;
    end;
end;

{ Closer for an angle construct with ALine[APos] = '<' and a tag/autolink start
  after it: <...>, <!-- ... -->, <![CDATA[ ... ]]>, <? ... ?>. Returns the index
  just past the closer, or -1 when unterminated (mid-typing). A tag may hold
  spaces in its attributes, so a plain <...> closes at the next '>'. }
function CloseAngle(const ALine: PChar; ALen, APos: Integer): Integer;
var
  q: Integer;
begin
  Result := -1;
  if APos + 1 >= ALen then Exit;
  if ALine[APos + 1] = '!' then
  begin
    if StartsWith(ALine, ALen, APos + 1, '![CDATA[') then
    begin
      q := APos + 9;
      while q + 2 < ALen do
        if (ALine[q] = ']') and (ALine[q + 1] = ']') and (ALine[q + 2] = '>') then
        begin
          Result := q + 3;
          Exit;
        end
        else
          Inc(q);
      Exit;
    end;
    if (ALen > APos + 3) and (ALine[APos + 2] = '-') and (ALine[APos + 3] = '-') then
    begin
      q := APos + 4;
      while q + 2 < ALen do
        if (ALine[q] = '-') and (ALine[q + 1] = '-') and (ALine[q + 2] = '>') then
        begin
          Result := q + 3;
          Exit;
        end
        else
          Inc(q);
      Exit;
    end;
  end;
  if ALine[APos + 1] = '?' then
  begin
    q := APos + 2;
    while q + 1 < ALen do
      if (ALine[q] = '?') and (ALine[q + 1] = '>') then
      begin
        Result := q + 2;
        Exit;
      end
      else
        Inc(q);
    Exit;
  end;
  q := APos + 1;
  while q < ALen do
    if ALine[q] = '>' then
    begin
      Result := q + 1;
      Exit;
    end
    else
      Inc(q);
end;

{ The <...> content is an autolink rather than an HTML tag: no spaces, and a
  :// or @ somewhere. }
function IsAutolinkContent(const ALine: PChar; s, e: Integer): Boolean;
var
  k: Integer;
begin
  Result := False;
  for k := s to e - 1 do
  begin
    if ALine[k] = ' ' then Exit;
    if ALine[k] = '@' then
    begin
      Result := True;
      Exit;
    end;
  end;
  for k := s to e - 3 do
    if (ALine[k] = ':') and (ALine[k + 1] = '/') and (ALine[k + 2] = '/') then
    begin
      Result := True;
      Exit;
    end;
end;

{ Next run of char c with the SAME length as the ARun-long opener at APos, with
  non-empty content between; returns the closer's first index or -1. Best-effort
  emphasis matching (interword allowed, as in CommonMark). }
function FindEmphClose(const ALine: PChar; ALen, APos, ARun: Integer;
  c: Char): Integer;
var
  q, r: Integer;
begin
  Result := -1;
  q := APos + ARun;
  while q < ALen do
  begin
    if ALine[q] = c then
    begin
      r := 0;
      while (q + r < ALen) and (ALine[q + r] = c) do
        Inc(r);
      if (r = ARun) and (q > APos + ARun) then
      begin
        Result := q;
        Exit;
      end;
      Inc(q, r);
    end
    else
      Inc(q);
  end;
end;

{ First index at/after pos where a bare URL ends: whitespace, a bracket/quote,
  or a non-ASCII byte (a bare URL is ASCII). }
function EndOfUrl(const ALine: PChar; ALen, pos: Integer): Integer;
var
  q: Integer;
begin
  q := pos;
  while q < ALen do
  begin
    case ALine[q] of
      ' ', #9, '<', '>', '[', ']', '(', ')', '"', #$27:
        Exit(q);
    end;
    if Byte(ALine[q]) >= $80 then Exit(q);
    Inc(q);
  end;
  Result := q;
end;

function MdScanLine(const ALine: PChar; ALen: Integer;
  var AFence: TFenceState; ASpan: PSpan; ASpanCap: Integer): Integer;
var
  n, pos, run, q, r, indent, k: Integer;
  fc: Char;
  infoOk, onlySpaces, isHeading, isBullet: Boolean;
begin
  Result := 0;
  n := 0;

  { --- fenced code: the one cross-line construct; the whole line is code --- }
  if AFence.InFence then
  begin
    { inside a fence: every line is code until a same-char run >= the opener
      with only spaces after it closes the fence }
    indent := 0;
    while (indent < ALen) and (indent < 3) and (ALine[indent] = ' ') do
      Inc(indent);
    if (indent < ALen) and (ALine[indent] = AFence.FenceChar) then
    begin
      run := 0;
      while (indent + run < ALen) and (ALine[indent + run] = AFence.FenceChar) do
        Inc(run);
      if run >= AFence.FenceLen then
      begin
        onlySpaces := True;
        for k := indent + run to ALen - 1 do
          if ALine[k] <> ' ' then
            onlySpaces := False;
        if onlySpaces then
          AFence.InFence := False;
      end;
    end;
    EmitSpan(ASpan, n, ASpanCap, 0, ALen, rsFence);
    Result := n;
    Exit;
  end;

  { --- opening fence: up to 3 spaces, then >=3 backticks or tildes --- }
  indent := 0;
  while (indent < ALen) and (indent < 3) and (ALine[indent] = ' ') do
    Inc(indent);
  if indent < ALen then
  begin
    fc := ALine[indent];
    if (fc = '`') or (fc = '~') then
    begin
      run := 0;
      while (indent + run < ALen) and (ALine[indent + run] = fc) do
        Inc(run);
      if run >= 3 then
      begin
        { a backtick fence's info string may not hold a backtick }
        infoOk := True;
        if fc = '`' then
          for k := indent + run to ALen - 1 do
            if ALine[k] = '`' then
              infoOk := False;
        if infoOk then
        begin
          EmitSpan(ASpan, n, ASpanCap, 0, ALen, rsFence);
          AFence.InFence := True;
          AFence.FenceChar := fc;
          AFence.FenceLen := Byte(run);
          Result := n;
          Exit;
        end;
      end;
    end;
  end;

  { --- ATX heading: up to 3 spaces, 1-6 '#', then a space/tab or end of line --- }
  indent := 0;
  while (indent < ALen) and (indent < 3) and (ALine[indent] = ' ') do
    Inc(indent);
  isHeading := False;
  if (indent < ALen) and (ALine[indent] = '#') then
  begin
    run := 0;
    while (indent + run < ALen) and (ALine[indent + run] = '#') do
      Inc(run);
    if (run <= 6) and
       ((indent + run >= ALen) or (ALine[indent + run] = ' ') or
        (ALine[indent + run] = #9)) then
      isHeading := True;
  end;
  if isHeading then
  begin
    EmitSpan(ASpan, n, ASpanCap, 0, ALen, rsHeading);
    Result := n;
    Exit;
  end;

  { --- inline: left to right; unmatched markup stays text --- }
  pos := 0;
  while pos < ALen do
  begin
    case ALine[pos] of
      '`':
        begin
          run := 0;
          while (pos + run < ALen) and (ALine[pos + run] = '`') do
            Inc(run);
          q := pos + run;
          r := -1;
          while q < ALen do
          begin
            if ALine[q] = '`' then
            begin
              r := 0;
              while (q + r < ALen) and (ALine[q + r] = '`') do
                Inc(r);
              if r = run then
                Break;
              Inc(q, r);
              r := -1;
            end
            else
              Inc(q);
          end;
          if r = run then
          begin
            EmitSpan(ASpan, n, ASpanCap, pos, pos + run, rsMarker);
            EmitSpan(ASpan, n, ASpanCap, pos + run, q, rsCode);
            EmitSpan(ASpan, n, ASpanCap, q, q + run, rsMarker);
            pos := q + run;
          end
          else
            Inc(pos, run);
        end;
      '<':
        begin
          if (pos + 1 < ALen) and
             (IsAlpha(ALine[pos + 1]) or
              (ALine[pos + 1] in ['/', '!', '?'])) then
          begin
            q := CloseAngle(ALine, ALen, pos);
            if q > 0 then
            begin
              if IsAutolinkContent(ALine, pos + 1, q - 1) then
                EmitSpan(ASpan, n, ASpanCap, pos, q, rsAutolink)
              else
                EmitSpan(ASpan, n, ASpanCap, pos, q, rsHtml);
              pos := q;
            end
            else
              Inc(pos);
          end
          else
            Inc(pos);
        end;
      '[':
        begin
          q := pos + 1;
          while (q < ALen) and (ALine[q] <> ']') do
            Inc(q);
          if q < ALen then
          begin
            EmitSpan(ASpan, n, ASpanCap, pos, pos + 1, rsMarker);
            EmitSpan(ASpan, n, ASpanCap, pos + 1, q, rsLinkText);
            EmitSpan(ASpan, n, ASpanCap, q, q + 1, rsMarker);
            if (q + 1 < ALen) and (ALine[q + 1] = '(') then
            begin
              r := q + 2;
              while (r < ALen) and (ALine[r] <> ')') do
                Inc(r);
              if r < ALen then
              begin
                EmitSpan(ASpan, n, ASpanCap, q + 1, q + 2, rsMarker);
                EmitSpan(ASpan, n, ASpanCap, q + 2, r, rsLinkDest);
                EmitSpan(ASpan, n, ASpanCap, r, r + 1, rsMarker);
                pos := r + 1;
              end
              else
                pos := q + 1;
            end
            else if (q + 1 < ALen) and (ALine[q + 1] = '[') then
            begin
              r := q + 2;
              while (r < ALen) and (ALine[r] <> ']') do
                Inc(r);
              if r < ALen then
              begin
                EmitSpan(ASpan, n, ASpanCap, q + 1, q + 2, rsMarker);
                EmitSpan(ASpan, n, ASpanCap, q + 2, r, rsLinkDest);
                EmitSpan(ASpan, n, ASpanCap, r, r + 1, rsMarker);
                pos := r + 1;
              end
              else
                pos := q + 1;
            end
            else
              pos := q + 1;
          end
          else
            Inc(pos);
        end;
      '*', '_':
        begin
          run := 0;
          while (pos + run < ALen) and (ALine[pos + run] = ALine[pos]) do
            Inc(run);
          { a line-initial "* " is a list bullet, not emphasis }
          isBullet := (ALine[pos] = '*') and (run = 1) and
                      (pos + 1 < ALen) and (ALine[pos + 1] = ' ');
          if isBullet then
          begin
            k := 0;
            while (k < pos) and (ALine[k] = ' ') do
              Inc(k);
            isBullet := (k = pos);
          end;
          if isBullet then
            Inc(pos, run)
          else
          begin
            q := FindEmphClose(ALine, ALen, pos, run, ALine[pos]);
            if q >= 0 then
            begin
              if run >= 2 then
              begin
                EmitSpan(ASpan, n, ASpanCap, pos, pos + run, rsMarker);
                EmitSpan(ASpan, n, ASpanCap, pos + run, q, rsStrong);
                EmitSpan(ASpan, n, ASpanCap, q, q + run, rsMarker);
              end
              else
              begin
                EmitSpan(ASpan, n, ASpanCap, pos, pos + 1, rsMarker);
                EmitSpan(ASpan, n, ASpanCap, pos + 1, q, rsEmph);
                EmitSpan(ASpan, n, ASpanCap, q, q + 1, rsMarker);
              end;
              pos := q + run;
            end
            else
              Inc(pos, run);
          end;
        end;
      else
        begin
          if (pos = 0) or (not UrlBoundaryPrev(ALine[pos - 1])) then
          begin
            if StartsWith(ALine, ALen, pos, 'http://') or
               StartsWith(ALine, ALen, pos, 'https://') or
               StartsWith(ALine, ALen, pos, 'ftp://') or
               StartsWith(ALine, ALen, pos, 'www.') or
               StartsWith(ALine, ALen, pos, 'mailto:') then
            begin
              q := EndOfUrl(ALine, ALen, pos);
              EmitSpan(ASpan, n, ASpanCap, pos, q, rsUrl);
              pos := q;
            end
            else
              Inc(pos);
          end
          else
            Inc(pos);
        end;
    end;
  end;
  Result := n;
end;

end.
