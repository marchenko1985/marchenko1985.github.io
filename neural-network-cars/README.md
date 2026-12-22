# Teach 100 cars to drive with five distance readings and a Save button

The fun part was watching a bad driver improve. A hundred cars start in the same lane. Some reverse, others go straight into traffic, and occasionally one steers around the first obstacle. Save that driver's brain, reload the page and watch a hundred variations try again.

I followed Radu Mariescu-Istodor's [JavaScript course](https://www.youtube.com/watch?v=Rs_rAxEsAvI) and [source repository](https://github.com/gniziemazity/Self-driving-car). The numbers below come from my 2022 copy. The code is a small independent reconstruction of the learning loop.

## What can a car see?

Five rays cover 90 degrees centered on the direction of travel. Each extends 100 canvas units. Find the nearest intersection with a road edge or traffic polygon along each ray. The intersection offset goes from zero at the car to one at the tip. Feed in `1 - offset`, or zero for a miss. An obstacle 20 units straight ahead gives a center reading of 0.8.

Each of six hidden neurons multiplies all five readings by its own weights, adds the products and switches on if the sum exceeds its threshold. Four output neurons repeat the operation and control forward, left, right and reverse independently. That is 30 + 24 weights and 10 thresholds. **A driver fits in 64 numbers.**

## Keep one driver unchanged

The first run starts with random numbers between −1 and 1. On later runs the first car keeps the saved brain. Each other car moves every number 10% of the way toward a new random value. A weight of 0.8 drawn toward −0.2 becomes 0.7. The independent copies matter because mutating a shared object would change the reference driver too.

```javascript
const random = () => 2 * Math.random() - 1
const list = (n, make) => Array.from({length: n}, make)
const layer = (inputs, outputs) => list(outputs, () => ({
  weights: list(inputs, random), bias: random()
}))
const fresh = () => [layer(5, 6), layer(6, 4)]

function drive(brain, sensors) {
  return brain.reduce((inputs, neurons) => neurons.map(({weights, bias}) => {
    const sum = weights.reduce((s, w, i) => s + w * inputs[i], 0)
    return Number(sum > bias)
  }), sensors)
}

function generation(saved) {
  const tweak = x => x + 0.1 * (random() - x)
  return list(100, (_, i) => {
    if (!saved) return fresh()
    const brain = JSON.parse(saved)
    if (i === 0) return brain
    for (const neurons of brain) for (const n of neurons) {
      n.bias = tweak(n.bias)
      n.weights = n.weights.map(tweak)
    }
    return brain
  })
}
```

Try this in a browser console after the functions above. The reconstruction uses its own storage key because its brain layout differs from the tutorial's.

```javascript
const brains = generation(localStorage.getItem('drivers-v1'))
console.log(drive(brains[0], [0, 0, 0.8, 0, 0]))
```

## Put the network on the road

1. Give every candidate the same starting pose and its own brain. My three-lane road had traffic starting in the center lane at y = −100, left at −200 and right at −300. The candidates could overlap each other. Only traffic and road edges counted as collisions.
2. On each animation frame, advance traffic, update sensors and apply the four controls to each surviving car. Stop a damaged car. Draw the population faintly, follow the leader with the camera and draw its network alongside the road.
3. Forward travel decreases y. The original picked the smallest y, even if that car had already crashed. Inspect the leader before saving. It might have traveled far by driving straight and getting lucky.
4. Save the selected brain and reload. Repeat when the new leader does better. Clear the saved brain to start over.

```javascript
// Each simulated car has a y coordinate and one entry from brains.
const leader = cars.reduce((a, b) => b.y < a.y ? b : a)
localStorage.setItem('drivers-v1', JSON.stringify(leader.brain))
// To reset instead, run localStorage.removeItem('drivers-v1') and reload.
```

No weights change during a drive. The human chooses the parent between runs. To see whether a winner learned anything beyond the original layout, move the first obstacle one lane over and run the unchanged car again. The saved file contains no score history, so I cannot say how many generations it took.
