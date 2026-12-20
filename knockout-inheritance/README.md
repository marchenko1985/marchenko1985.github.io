# Keep Knockout observables separate when inheriting a question model

Experience and language questions share an ID, importance and answer. The language question also computes its label from a language. My [first example](questions.html.txt) creates one base instance on each prototype. With just one question of each type it looks correct. Create two experience questions and both can end up writing to the same inherited observable.

Initialize state on each instance. Use the prototype for methods. Here is a reduced version for the experience question.

```js
function QuestionBaseModel(options) {
  this.id = ko.observable(options.id)
  this.importance = ko.observable(options.importance)
  this.answer = ko.observable(options.answer)
}

function QuestionExperienceModel(options) {
  QuestionBaseModel.call(this, options)
  this.name = ko.observable(options.name)
  this.answerOptions = ['little', '2+ years', 'huge']
}
QuestionExperienceModel.prototype = Object.create(QuestionBaseModel.prototype)
QuestionExperienceModel.prototype.constructor = QuestionExperienceModel
```

A useful regression test is to change the second answer and confirm that the first stays unchanged. The [mixed-model editor](../knockout-multiple-models-editable-list/README.md) has the same concern.
