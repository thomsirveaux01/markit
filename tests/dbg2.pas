{$mode objfpc}{$H+}
program dbg2;
uses cmark;
var
  p: TParser;
  b: PBlock;
  out: string;
procedure W(const S: string); begin out := out + S; end;
begin
  p := TParser.Create;
  try
    Writeln('--- parsing ---');
    b := p.Parse('[foo]: /foo-url "foo"'#10 +
                 '[bar]: /bar-url'#10 +
                 '  "bar"'#10 +
                 '[baz]: /baz-url'#10 +
                 ''#10 +
                 '[foo],'#10 +
                 '[bar],'#10 +
                 '[baz]');
    Writeln('--- parsed, rendering ---');
    RenderBlockToStream(b, @W, flavorCommonMark);
    Writeln('--- rendered: ---');
    Writeln(out);
  finally
    p.Destroy;
  end;
end.
