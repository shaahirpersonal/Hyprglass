// Parse arithmetic only. The input never goes to a shell or a JS evaluator.
function calculate(input) {
    const text = input.replace(/^=/, "").replace(/×/g, "*").replace(/÷/g, "/")
    if (text.length > 160) return ""
    const tokens = text.match(/(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?|\S/g) || []
    let pos = 0
    function take(symbol) {
        if (tokens[pos] !== symbol) return false
        pos++
        return true
    }
    function factor() {
        if (take("-")) return -factor()
        if (take("+")) return factor()
        let value
        if (take("(")) {
            value = sum()
            if (!take(")")) return NaN
        } else {
            value = Number(tokens[pos++])
        }
        if (take("%")) value /= 100
        if (take("^")) value = Math.pow(value, factor())
        return value
    }
    function product() {
        let value = factor()
        while (true) {
            if (take("*")) value *= factor()
            else if (take("/")) value /= factor()
            else return value
        }
    }
    function sum() {
        let value = product()
        while (true) {
            if (take("+")) value += product()
            else if (take("-")) value -= product()
            else return value
        }
    }
    const result = sum()
    return pos === tokens.length && Number.isFinite(result) ? String(Number(result.toPrecision(14))) : ""
}
