# Train a PHP perceptron on 8×8 line and outline patterns

Flatten each grid into 64 binary inputs in row order. The classifier returns `1` for a weighted sum above 100 and `-1` otherwise. I used `1` for box outlines (called “square” in the code) and `-1` for lines. On a mistake, each active pixel’s weight changes by the target label.

The first version tested `isset($filename)` immediately after assigning the filename. That skipped training even when `w1.txt` didn’t exist. The corrected branch checks the file itself. Use only a trusted local weight file. Changing the dimensions requires changing the constructor, every vector and the stored weights together.

The last four grids are probes. Initial weights are random and training makes a single pass, so the labels printed by one run aren’t evidence that the classifier learned shape independently of position or pixel count. The restricted deserialization option in this revision requires PHP 7 or later.

```php
<?php
/**
    * Simple Perceptron.
    *
    */
class Perceptron
{
    private $W;     // weights
    private $size;
    private $porog;

    /**
        * Asking perceptron.
        * Activation function
        *
        * @param array $vector
        * @return int
        */
    public function ask($vector) {
        $sum = 0;
        for($i=0;$i<count($vector);$i++) {
            $sum += $vector[$i]*$this->W[$i];
        }
        if($sum > $this->porog) return 1;
        return -1;
    }

    /**
        * Constructor
        * arg - dimensions of perceptron
        *
        * @param int $n
        */
    public function __construct($n) {
        $this->size    = $n;
        $this->porog    = 100;
        $this->init_weight();
    }

    /**
        * Initializing start weights.
        * Random
        *
        */
    public function init_weight() {
        for($i=0;$i<$this->size;$i++) $this->W[] = rand(0, 10);
    }

    /**
        * Saving to file
        * If file exists - overwrite
        *
        * @param string $filename
        */
    public function weight_save($filename) {
        $serialize = serialize($this->W);
        fwrite( fopen($filename,"w"), $serialize);
    }

    /**
        * Load weights from file
        *
        *
        * @param string $filename
        */
    public function weight_load($filename) {
        $this->W = unserialize(file_get_contents($filename), array("allowed_classes" => false));
    }

    public function teach($vector, $d) {
        if($d!=$this->ask($vector)) {
            // teach
            for($i=0;$i<$this->size;$i++) {
                $this->W[$i] += $d*$vector[$i];
            }
        }
    }
}

/**
    * Example
    */
$filename = 'w1.txt';

/**
    * Perceptron will try to distinguish squares and lines.
    * Notice that we are asking about figures,
    * that were not used in teaching process.
    */

$neural = new Perceptron(64); // matrix will be 8x8, dimension 64.

if(!is_file($filename)) {
    /**
        * Learning squares
        */
    $v1 = array(1, 1, 1, 1, 1, 1, 1, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 1, 1, 1, 1, 1, 1, 1);
    $neural->teach( $v1, 1 );

    $v1 = array(0, 1, 1, 1, 1, 1, 1, 1,
                0, 1, 0, 0, 0, 0, 0, 1,
                0, 1, 0, 0, 0, 0, 0, 1,
                0, 1, 0, 0, 0, 0, 0, 1,
                0, 1, 0, 0, 0, 0, 0, 1,
                0, 1, 0, 0, 0, 0, 0, 1,
                0, 1, 0, 0, 0, 0, 0, 1,
                0, 1, 1, 1, 1, 1, 1, 1);
    $neural->teach( $v1, 1 );

    $v1 = array(0, 0, 0, 0, 0, 0, 0, 0,
                1, 1, 1, 1, 1, 1, 1, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 1, 1, 1, 1, 1, 1, 1);
    $neural->teach( $v1, 1 );

    $v1 = array(0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                1, 1, 1, 1, 1, 1, 1, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 1, 1, 1, 1, 1, 1, 1);
    $neural->teach( $v1, 1 );

    $v1 = array(0, 0, 1, 1, 1, 1, 1, 1,
                0, 0, 1, 0, 0, 0, 0, 1,
                0, 0, 1, 0, 0, 0, 0, 1,
                0, 0, 1, 0, 0, 0, 0, 1,
                0, 0, 1, 0, 0, 0, 0, 1,
                0, 0, 1, 0, 0, 0, 0, 1,
                0, 0, 1, 1, 1, 1, 1, 1,
                0, 0, 0, 0, 0, 0, 0, 0);
    $neural->teach( $v1, 1 );

    $v1 = array(1, 1, 1, 1, 1, 1, 1, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 0, 0, 0, 0, 0, 0, 1,
                1, 1, 1, 1, 1, 1, 1, 1);
    $neural->teach( $v1, 1 );

    /**
        * Teaching lines.
        */
    $v1 = array(1, 1, 1, 1, 1, 1, 1, 1,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0);
    $neural->teach( $v1,-1 );

    $v1 = array(0, 0, 0, 0, 0, 0, 0, 1,
                0, 0, 0, 0, 0, 0, 1, 0,
                0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 1, 0, 0, 0,
                0, 0, 0, 1, 0, 0, 0, 0,
                0, 0, 1, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0,
                1, 0, 0, 0, 0, 0, 0, 0);
    $neural->teach( $v1,-1 );

    $v1 = array(0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                1, 1, 1, 1, 1, 1, 1, 1,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0,
                0, 0, 0, 0, 0, 0, 0, 0);
    $neural->teach( $v1, -1 );

    $v1 = array(0, 1, 0, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0);
    $neural->teach( $v1,-1 );

    $v1 = array(1, 0, 0, 0, 0, 0, 0, 0,
                0, 1, 0, 0, 0, 0, 0, 0,
                0, 0, 1, 0, 0, 0, 0, 0,
                0, 0, 0, 1, 0, 0, 0, 0,
                0, 0, 0, 0, 1, 0, 0, 0,
                0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 0, 0, 1, 0,
                0, 0, 0, 0, 0, 0, 0, 1);
    $neural->teach( $v1,-1 );

    $v1 = array(0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 0, 1, 0, 0,
                0, 0, 0, 0, 0, 1, 0, 0);
    $neural->teach( $v1,-1 );

    /**
        * End teaching.
        * Write weights to file.
        */
    $neural->weight_save($filename);
} else {
    // If we already learned something - load weight from file.
    $neural->weight_load($filename);
}

// Square, that was not been in teaching program
$v1 = array(0, 0, 1, 1, 1, 1, 1, 1,
            0, 0, 1, 0, 0, 0, 0, 1,
            0, 0, 1, 0, 0, 0, 0, 1,
            0, 0, 1, 0, 0, 0, 0, 1,
            0, 0, 1, 0, 0, 0, 0, 1,
            0, 0, 1, 0, 0, 0, 0, 1,
            0, 0, 1, 0, 0, 0, 0, 1,
            0, 0, 1, 1, 1, 1, 1, 1);
echo $neural->ask( $v1 )==1?"square":"line";
echo "<br />";
// Another square
$v1 = array(0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 1, 1, 1, 1, 1, 0,
            0, 0, 1, 0, 0, 0, 1, 0,
            0, 0, 1, 0, 0, 0, 1, 0,
            0, 0, 1, 0, 0, 0, 1, 0,
            0, 0, 1, 0, 0, 0, 1, 0,
            0, 0, 1, 1, 1, 1, 1, 0,
            0, 0, 0, 0, 0, 0, 0, 0);
echo $neural->ask( $v1 )==1?"square":"line";
echo "<br />";

// Now what about lines
$v1 = array(0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            1, 1, 1, 1, 1, 1, 1, 1,
            0, 0, 0, 0, 0, 0, 0, 0);
echo $neural->ask( $v1 )==1?"square":"line";
echo "<br />";

// Asking about 5 cells length line rather than 8.
$v1 = array(0, 0, 0, 0, 1, 0, 0, 0,
            0, 0, 0, 1, 0, 0, 0, 0,
            0, 0, 1, 0, 0, 0, 0, 0,
            0, 1, 0, 0, 0, 0, 0, 0,
            1, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0, 0);

echo $neural->ask( $v1 )==1?"square":"line";
echo "<br />";
```
