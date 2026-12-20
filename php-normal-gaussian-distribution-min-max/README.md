# Generate normal samples in PHP with the Box–Muller transform

I plotted ten uniform integers from 1 to 10 alongside ten rounded normal samples. The original function called its inputs `min` and `max`, but a normal distribution has no hard bounds. Its formula `(max - min) / 2` gave 4.5 for this example. The midpoint of 1 and 10 is 5.5.

![Original ten draws plotted as two series](rnd_vb_gauss.png)

This revision accepts the mean and standard deviation directly. The first uniform draw must stay above zero because `log(0)` is undefined. Rounding changes the distribution and still allows values outside 1–10. To see the shape, count frequencies over many draws. A ten-point trace only shows individual samples.

```php
<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<title>Gauss test</title>
<script type="text/javascript" src="https://www.gstatic.com/charts/loader.js"></script>
<script type="text/javascript">
google.charts.load("current", {packages:["corechart"]});
google.charts.setOnLoadCallback(drawChart);
function drawChart() {
    var data = new google.visualization.DataTable();
    data.addColumn('string', 'Iteration');
    data.addColumn('number', 'Random');
    data.addColumn('number', 'Gauss');
    data.addRows([
        <?php genrows()?>
    ]);

    var chart = new google.visualization.AreaChart(
        document.getElementById('chart')
    );

    chart.draw(
        data,
        {
            width: 600,
            height: 400,
            title: 'Rand vs Gauss'
    });
}
</script>
</head>

<body>
    <div id="chart"></div>
</body>
</html>
<?php

function gauss($mean, $std_dev) {
    $x = (rand() + 1.0) / (getrandmax() + 1.0);
    $y = rand() / (getrandmax() + 1.0);
    $u = sqrt(-2 * log($x)) * cos(2 * pi() * $y);
    return $mean + $std_dev * $u;
}

function genrows() {
    $rows = array();
    for($i = 1; $i <= 10; $i++) {
        $r = rand(1,10);
        $g = round(gauss(5.5, 1));
        $rows[] = "['$i', $r, $g]";
    }
    echo implode(',', $rows);
}
```
