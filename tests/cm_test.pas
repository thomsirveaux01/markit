(*!
 * cm_test.pas — CommonMark compliance harness (native build only).
 *
 * Runs all spec examples through the parser + HTML renderer and reports
 * pass/fail. Compile natively (x86_64) — this is a dev/test tool, not
 * shipped to DOS.
 *!*)
{$mode objfpc}{$H+}
program cm_test;

uses
  cmark;

var
  gTests: array of record n: Integer; md, html: string; end;
  gCount: Integer;
  gOut: string;

function TrimRightLocal(const S: string): string; forward;

procedure AddTest(n: Integer; const md, html: string);
begin
  if gCount = Length(gTests) then
    SetLength(gTests, Length(gTests) + 64);
  gTests[gCount].n := n;
  gTests[gCount].md := md;
  gTests[gCount].html := html;
  Inc(gCount);
end;

procedure WriteStr(const S: string);
begin
  gOut := gOut + S;
end;

function RenderDoc(const md: string): string;
var
  p: TParser;
  b: PBlock;
begin
  gOut := '';
  p := TParser.Create;
  try
    b := p.Parse(md);
    RenderBlockToStream(b, @WriteStr);
  finally
    p.Destroy;
  end;
  Result := TrimRightLocal(gOut);
end;

function TrimRightLocal(const S: string): string;
var
  i: Integer;
begin
  i := Length(S);
  while (i > 0) and (S[i] in [' ', #9, #10, #13]) do
    Dec(i);
  Result := Copy(S, 1, i);
end;

function Norm(const S: string): string;
begin
  Result := TrimRightLocal(S);
end;

function QuotedStr(const S: string): string;
var
  i: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(S) do
  begin
    c := S[i];
    if c = #10 then Result := Result + '\n'
    else if c = #9 then Result := Result + '\t'
    else if c = #13 then Result := Result + '\r'
    else Result := Result + c;
  end;
end;

var
  i: Integer;
  got, want: string;
  pass, fail: Integer;
  showFail: Boolean;
begin
  {$I spec_data.inc}
  pass := 0;
  fail := 0;
  showFail := True;
  for i := 0 to gCount - 1 do
  begin
    got := RenderDoc(gTests[i].md);
    want := Norm(gTests[i].html);
    if got = want then
      Inc(pass)
    else
    begin
      Inc(fail);
      if showFail then
      begin
        Writeln('FAIL example ', gTests[i].n);
        Writeln('  MD:   ', QuotedStr(gTests[i].md));
        Writeln('  WANT: ', QuotedStr(want));
        Writeln('  GOT:  ', QuotedStr(got));
      end;
    end;
  end;
  Writeln;
  Writeln('Total: ', gCount, '  Pass: ', pass, '  Fail: ', fail);
  if gCount > 0 then
    Writeln('Compliance: ', (pass * 10000 div gCount) div 100, '.', (pass * 10000 div gCount) mod 100, '%');
end.
