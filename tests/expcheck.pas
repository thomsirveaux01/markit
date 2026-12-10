(*!
 * expcheck.pas - on-target export byte-identity probe: the app's export
 * pipeline minus the TUI, over a fixed input set, one flavour per build
 * (-dGFM compiles the GFM engine; no define = CommonMark).
 *
 * WHY: the native gates (cm_test, gfm_test, corpus) prove the engine on the
 * host; this proves the ppcross8086 build of the same engine emits identical
 * bytes on i8086. For each input it replicates the app's export exactly -
 * raw byte read, line split on #13/#10, #10 join, DOCTYPE wrapper with the
 * escaped filename title, RenderBlockToStream, 512-byte buffered BlockWrite
 * (string accumulation is a 16-bit trap: a longstring tops out at 32,767 B)
 * - and writes <tag>.<flavour>.HTM plus an EXPRESULT.TXT log.
 *
 * RUN native (repo root; fresh output dir, a stale .ppu is a trap):
 *   D=$(mktemp -d); fpc -Cr -Co -Ci [-dGFM] -Fu"$PWD/core" -FE"$D" tests/expcheck.pas \
 *     && (cd "$D" && cp "$PWD/sample.md" SAMPLE.MD \
 *          && cp "$PWD/tests/gfmref.md" GFMREF.MD \
 *          && cp "$PWD/tests/gfmext.md" GFMEXT.MD && ./expcheck)
 *   outputs (CM build): S1CM.HTM G1CM.HTM E1CM.HTM; (-dGFM build):
 *   S1GFM.HTM G1GFM.HTM E1GFM.HTM
 * RUN DOS (container, docs/harness-dosbox.md): build with the shipped recipe
 *   plus -Fu<dir>, stage EXPCHECK.EXE + the three .MD on C:, AUTOEXEC.BAT
 *   runs EXPCHECK then ECHO EXPDONE; read the .HTM back with mtype and cmp
 *   against the native output. Inputs must be byte-identical on both sides
 *   (verify before trusting any mismatch).
 !*)
{$mode objfpc}{$H+}
program expcheck;

uses
  cmark;

const
  IOBUF = 4096;
  HtmlBufSize = 512;
  NFILES = 3;
  FNames: array[0..NFILES - 1] of string =
    ('SAMPLE.MD', 'GFMREF.MD', 'GFMEXT.MD');
  FTags:  array[0..NFILES - 1] of string = ('S1', 'G1', 'E1');
  {$IFDEF GFM}
  FExt:   array[0..0] of string = ('GFM');
  {$ELSE}
  FExt:   array[0..0] of string = ('CM');
  {$ENDIF}

var
  RLog: Text;
  OutFile: file of Byte;
  OutOpen, OutFailed: Boolean;
  OutBuf: array[0..HtmlBufSize - 1] of Byte;
  OutLen: Integer;

procedure OutFlush;
var
  n, err: LongInt;
begin
  if (OutLen = 0) or (not OutOpen) then Exit;
  {$I-}
  BlockWrite(OutFile, OutBuf, OutLen, n);
  err := IoResult;
  {$I+}
  if (n <> OutLen) or (err <> 0) then OutFailed := True;
  OutLen := 0;
end;

procedure OutRaw(const s: string);
var
  i, n, left: Integer;
begin
  if (not OutOpen) or OutFailed then Exit;
  i := 1;
  left := Length(s);
  while left > 0 do
  begin
    n := HtmlBufSize - OutLen;
    if n > left then n := left;
    Move(s[i], OutBuf[OutLen], n);
    Inc(OutLen, n);
    Inc(i, n);
    Dec(left, n);
    if OutLen = HtmlBufSize then OutFlush;
  end;
end;

procedure HtmlAppend(const s: string);
begin
  OutRaw(s);
end;

{ Verbatim from dos/markit.pas: the title must match the app's byte for byte. }
function EscapeHtml(const s: string): string;
var
  i: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(s) do
  begin
    c := s[i];
    case c of
      '<':  Result := Result + '&lt;';
      '>':  Result := Result + '&gt;';
      '&':  Result := Result + '&amp;';
      '"':  Result := Result + '&quot;';
    else
      Result := Result + c;
    end;
  end;
end;

function ExtractFileName(const path: string): string;
var
  i: Integer;
begin
  i := Length(path);
  while (i > 0) and (path[i] <> '\') and (path[i] <> '/') do Dec(i);
  Result := Copy(path, i + 1, Length(path) - i);
end;

{ Raw byte read, chunked: ReadFileAll's semantics minus the error bookkeeping. }
function ReadFileAll(const path: string; var data: string): Boolean;
var
  f: file of Byte;
  n, err: LongInt;
  buf: PByte;
begin
  data := '';
  Result := False;
  {$I-}
  try
    Assign(f, path);
    Reset(f);
    err := IoResult;
    if err <> 0 then Exit;
    GetMem(buf, IOBUF);
    if buf = Nil then
    begin
      Close(f);
      IoResult;
      Exit;
    end;
    try
      repeat
        BlockRead(f, buf^, IOBUF, n);
        err := IoResult;
        if err <> 0 then
        begin
          Close(f);
          IoResult;
          Exit;
        end;
        if n = 0 then Break;
        SetLength(data, Length(data) + n);
        Move(buf^, data[Length(data) - n + 1], n);
      until False;
    finally
      FreeMem(buf);
    end;
    Close(f);
    err := IoResult;
    if err <> 0 then Exit;
    Result := True;
  except
    Result := False;
  end;
  {$I+}
end;

{ Split on #13/#10 (CRLF as a unit) and rejoin with #10: the net effect of
  LoadFile's split plus ExportHtml's join, in one pass. Two identical scans,
  one SetLength, Move per line - the app's ExportHtml pattern: a
  `Result := Result + ...` chain corrupts on i8086 once the heap carries the
  churn of a prior large export (second-export anomaly, docs/gfm.md). }
function BuildBody(const data: string): string;
var
  i, start, n, pos: Integer;
  c: Char;
  first: Boolean;
begin
  { pass 1 - the exact joined size, same scan as pass 2 so the two cannot
    disagree (the DoSplit rule). }
  n := 0;
  first := True;
  start := 1;
  i := 1;
  while i <= Length(data) do
  begin
    c := data[i];
    if (c = #13) or (c = #10) then
    begin
      if not first then Inc(n);
      Inc(n, i - start);
      first := False;
      if (c = #13) and (i < Length(data)) and (data[i + 1] = #10) then
        Inc(i, 2)
      else
        Inc(i);
      start := i;
    end
    else
      Inc(i);
  end;
  if start <= Length(data) then
  begin
    if not first then Inc(n);
    Inc(n, Length(data) - start + 1);
  end;

  SetLength(Result, n);
  pos := 1;
  first := True;
  start := 1;
  i := 1;
  while i <= Length(data) do
  begin
    c := data[i];
    if (c = #13) or (c = #10) then
    begin
      if not first then
      begin
        Result[pos] := #10;
        Inc(pos);
      end;
      if i > start then Move(data[start], Result[pos], i - start);
      Inc(pos, i - start);
      first := False;
      if (c = #13) and (i < Length(data)) and (data[i + 1] = #10) then
        Inc(i, 2)
      else
        Inc(i);
      start := i;
    end
    else
      Inc(i);
  end;
  if start <= Length(data) then
  begin
    if not first then
    begin
      Result[pos] := #10;
      Inc(pos);
    end;
    Move(data[start], Result[pos], Length(data) - start + 1);
  end;
end;

function ExportOne(const inName, outName: string): Boolean;
var
  p: PParser;
  root: PBlock;
  data, body, title: string;
  err: Integer;
begin
  Result := False;
  if not ReadFileAll(inName, data) then
  begin
    WriteLn(RLog, 'READFAIL ', inName);
    Exit;
  end;
  body := BuildBody(data);
  data := '';
  title := EscapeHtml(ExtractFileName(inName));
  New(p, Create);
  try
    try
      root := p^.Parse(body);
      if CmarkOutOfMemory then
      begin
        WriteLn(RLog, 'OOM ', inName);
        Exit;
      end;
    except
      WriteLn(RLog, 'EXCEPTION ', inName);
      Exit;
    end;
    body := '';
    Assign(OutFile, outName);
    {$I-}
    Rewrite(OutFile);
    err := IoResult;
    {$I+}
    if err <> 0 then
    begin
      WriteLn(RLog, 'NOFILE ', outName, ' err=', err);
      Exit;
    end;
    OutOpen := True;
    OutLen := 0;
    OutFailed := False;
    try
      OutRaw('<!DOCTYPE html>'#10'<html>'#10'<head>'#10'<meta charset="utf-8">'#10'<title>');
      OutRaw(title);
      OutRaw('</title>'#10'</head>'#10'<body>'#10);
      RenderBlockToStream(root, @HtmlAppend);
      OutRaw(#10'</body>'#10'</html>'#10);
      OutFlush;
    except
      WriteLn(RLog, 'RENDEREXC ', outName);
    end;
    p^.FreeTree;
    {$I-}
    Close(OutFile);
    err := IoResult;
    {$I+}
    OutOpen := False;
    if (err <> 0) or OutFailed then
    begin
      WriteLn(RLog, 'WRITEFAIL ', outName);
      Exit;
    end;
    Result := True;
  finally
    Dispose(p);
  end;
end;

var
  i, k: Integer;
  ok: Boolean;
begin
  Assign(RLog, 'EXPLOG.TXT');
  Rewrite(RLog);
  WriteLn(RLog, 'EXPCHECK v1');
  for i := 0 to NFILES - 1 do
    for k := 0 to High(FExt) do
    begin
      ok := ExportOne(FNames[i], FTags[i] + FExt[k] + '.HTM');
      if ok then WriteLn(RLog, 'OK ', FTags[i] + FExt[k] + '.HTM');
    end;
  WriteLn(RLog, 'EXPCHECK DONE');
  Close(RLog);
  WriteLn('EXPCHECK DONE');
end.
