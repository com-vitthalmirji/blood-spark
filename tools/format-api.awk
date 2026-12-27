# Turn `blood map --docs` output into a readable Markdown reference page.
/^[a-zA-Z0-9_\/.]+\.blood:$/ {
    sub(/:$/, "")
    print "\n## " $0 "\n"
    next
}
/^  / {
    line = $0
    sub(/^  /, "", line)
    idx = index(line, "  // ")
    if (idx > 0) {
        sig = substr(line, 1, idx - 1)
        doc = substr(line, idx + 5)
        print "**`" sig "`**"
        print ""
        print doc
        print ""
    } else {
        print "**`" line "`**"
        print ""
    }
    next
}
