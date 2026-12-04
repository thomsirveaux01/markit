# Attribute-run reader for the DOSBox container's colour text page.
#
# WHY: the obvious "inverse == bit 7" test is BLIND here. A theme can make the dialog
# field $70 and its inverse $07, so a selected row carries NO bit-7 byte and reads as
# unselected. Print the attribute runs instead and compare the SAME row before and
# after the action -- the differential is the evidence, not any absolute attribute.
#
# Run: python3 /root/aruns.py ROW [ROW...]          (0-based rows, as vread.py prints)
import sys, urllib.request
TOK = open('/root/.config/dosbox-automation/webserver/api_token').read().strip()
def rowcells(row):
    req = urllib.request.Request('http://localhost:8386/api/v1/memory/0xB800/0/4000',
                                 headers={'Authorization':'Bearer '+TOK,'Host':'localhost'})
    raw = urllib.request.urlopen(req, timeout=10).read()
    s = row*160
    return [(raw[s+2*i], raw[s+2*i+1]) for i in range(80)]
def runs(row, lo=1, hi=80):
    cells = rowcells(row)
    out, cur, start = [], None, None
    for i in range(lo-1, hi):
        a = cells[i][1]
        if a != cur:
            if cur is not None: out.append((start, i, cur))
            cur, start = a, i+1
    out.append((start, hi, cur))
    return [(a,b,"%02X"%c) for a,b,c in out]
if __name__ == '__main__':
    for row in (int(x) for x in sys.argv[1:]):
        text = ''.join(chr(c) if 32 <= c < 127 else ' ' for c,a in rowcells(row)).rstrip()
        print('%2d |%-76s' % (row, text))
        print('   attr runs (col1..colN attr): %s' % '  '.join('%d..%d $%s' % r for r in runs(row)))
