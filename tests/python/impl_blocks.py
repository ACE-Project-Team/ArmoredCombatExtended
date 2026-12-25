"""Insert largeworld override blocks into missile definition files.

One-off batch tool kept for repeatability: each job is (gun id, comment lines,
[(key, value, inline-comment)]) inserted after the predictiondelay line of the
definition's round table. Endings follow each file's legacy CRLF convention.
"""
import re
import sys


def insert(path, jobs):
    data = open(path, "rb").read().decode("utf-8")
    eol = "\r\n"
    count = 0
    for mid, comments, keys in jobs:
        start = data.find(f'ACE.DefineGun("{mid}"')
        assert start != -1, mid
        end = data.find("ACE.DefineGun(", start + 10)
        block = data[start:end if end != -1 else len(data)]
        assert "largeworld" not in block, f"{mid} already has largeworld"
        m = re.search(r"predictiondelay[^\n]*\r?\n", block)
        assert m, mid
        lines = [""]
        lines.append("\t\tlargeworld\t\t\t= {")
        for c in comments:
            lines.append(f"\t\t\t-- {c}")
        for k, v, cm in keys:
            line = f"\t\t\t{k}\t\t\t\t= {v},"
            if cm:
                line += f" -- {cm}"
            lines.append(line)
        lines.append("\t\t},")
        lines.append("")
        insertion = eol.join(lines) + eol
        abs_pos = start + m.end()
        data = data[:abs_pos] + insertion + data[abs_pos:]
        count += 1

    open(path, "wb").write(data.encode("utf-8"))
    print(f"inserted {count} largeworld blocks into {path}")


def main():
    module = sys.argv[1]
    target = sys.argv[2]
    jobs_module = __import__(module)
    insert(target, jobs_module.JOBS)


if __name__ == "__main__":
    main()
