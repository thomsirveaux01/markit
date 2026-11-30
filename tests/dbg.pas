(*!
 * dbg.pas — progress-printing harness to locate a hanging spec example.
 * Prints + flushes "TEST <n> :: <md snippet>" before each render. The last
 * line printed before a hang identifies the culprit.
 *!*)
{$mode objfpc}{$H+}
program dbg;

uses
  cmark;

var
  gTests: array of record n: Integer; md, html: string; end;
  gCount: Integer;
  gOut: string;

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

function Snip(const S: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
  begin
    if i > 48 then Break;
    if S[i] = #10 then Result := Result + '\n'
    else if S[i] = #9 then Result := Result + '\t'
    else Result := Result + S[i];
  end;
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
  Result := gOut;
end;

var
  i: Integer;
begin
  {$I spec_data.inc}
  for i := 0 to gCount - 1 do
  begin
    Writeln('TEST ', gTests[i].n, ' :: ', Snip(gTests[i].md));
    Flush(Output);
    RenderDoc(gTests[i].md);
  end;
  Writeln('DONE all ', gCount);
  Flush(Output);
end.
