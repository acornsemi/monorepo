# Common helpers for the ICU and Inetutils GN generators. The caller provides
# fail() and WORK_DIR, including the current Makefile's make-values file.

gn_quote='
    function quote(value,    i, c, out) {
        out = "\""
        for (i = 1; i <= length(value); i++) {
            c = substr(value, i, 1)
            if (c == "\\" || c == "\"" || c == "$") c = "\\" c
            else if (c == "\t") c = "\\t"
            else if (c == "\r") c = "\\r"
            else if (c == "\n") c = "\\n"
            out = out c
        }
        return out "\""
    }'

# Pass 1 as the third argument to keep repeated flags in their original order.
gn_list() {
    GN_PREFIX="${2:-}" awk -v name="$1" -v repeats="${3:-0}" "$gn_quote"'
        BEGIN { print name " = [" }
        repeats || !seen[$0]++ { print "  " quote(ENVIRON["GN_PREFIX"] $0) "," }
        END { print "]" }
    '
}

# Split quoted compiler flags without evaluating shell substitutions. Inside
# double quotes, preserve backslashes except before a quote or backslash.
flag_words() {
    awk -v prefix="${1:-}" '
        function fail(message) { print "autotools_gn: " message > "/dev/stderr"; exit 1 }
        function emit() {
            if (!active) return
            if (prefix != "" && (index(word, prefix) != 1 || length(word) == length(prefix)))
                fail("unsupported flag: " word)
            print substr(word, length(prefix) + 1)
            word = ""; active = 0
        }
        { text = text $0 "\n" }
        END {
            for (i = 1; i <= length(text); ++i) {
                c = substr(text, i, 1)
                if (quote == "\047") {
                    if (c == quote) quote = ""
                    else word = word c
                } else if (c == "\\") {
                    if (++i >= length(text)) fail("unterminated flag escape")
                    c = substr(text, i, 1)
                    if (quote == "\"" && c != "\\" && c != "\"") word = word "\\"
                    word = word c; active = 1
                } else if (quote == "\"") {
                    if (c == quote) quote = ""
                    else word = word c
                } else if (c == "\047" || c == "\"") {
                    quote = c; active = 1
                } else if (c ~ /[[:space:]]/) emit()
                else { word = word c; active = 1 }
            }
            if (quote != "") fail("unterminated flag quote")
            emit()
        }
    '
}

make_value() {
    awk -v name="GN_$1=" '
        index($0, name) == 1 {
            ++count
            value = substr($0, length(name) + 1)
            sub(/^[[:space:]]+/, "", value)
            sub(/[[:space:]]+$/, "", value)
            print value
        }
        END { if (count != 1) exit 1 }
    ' "$WORK_DIR/make-values" || fail "missing or duplicate make variable: $1"
}
