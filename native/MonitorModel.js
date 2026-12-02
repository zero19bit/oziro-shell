function rates(previous, current, key) {
    if (!previous || !current || current.time <= previous.time) return null;
    var before = previous[key], after = current[key];
    if (!before || !after) return null;
    var total = [0, 0], seen = 0;
    Object.keys(after).forEach(function (name) {
        if (!Object.prototype.hasOwnProperty.call(before, name)) return;
        var first = after[name][0] - before[name][0], second = after[name][1] - before[name][1];
        if (first < 0 || second < 0) return;
        total[0] += first;
        total[1] += second;
        seen++;
    });
    if (!seen) return null;
    var seconds = current.time - previous.time;
    return [total[0] / seconds, total[1] / seconds];
}

function processes(rows, previous, seconds, ticksPerSecond) {
    var ticks = {};
    previous.forEach(function (row) { ticks[row.pid + ":" + row.start] = row.ticks; });
    return rows.map(function (row) {
        var delta = row.ticks - ticks[row.pid + ":" + row.start];
        var cpu = seconds > 0 && ticksPerSecond > 0 && delta >= 0 ? 100 * delta / (seconds * ticksPerSecond) : -1;
        return Object.assign({}, row, {cpu: cpu});
    });
}
