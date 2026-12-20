# Train a small Keras intent classifier for canned replies

I wanted to see whether a bot could answer routine Slack messages for me. This [tutorial experiment](https://towardsdatascience.com/how-to-build-your-own-chatbot-using-deep-learning-bb41f970e281) recognized a few familiar phrases. It selected an intent and picked one of its stored responses at random. I did not integrate it with Slack.

Save the sample as `intents.json` beside [train.py](train.py) and [chat.py](chat.py).

```json
{
  "intents": [
    { "tag": "greeting", "patterns": ["Hi", "Hey", "Is anyone there?", "Hello", "Hay"], "responses": ["Hello", "Hi", "Hi there"] },
    {
      "tag": "goodbye",
      "patterns": ["Bye", "See you later", "Goodbye"],
      "responses": ["See you later", "Have a nice day", "Bye! Come back again"]
    },
    {
      "tag": "thanks",
      "patterns": ["Thanks", "Thank you", "That's helpful", "Thanks for the help"],
      "responses": ["Happy to help!", "Any time!", "My pleasure", "You're most welcome!"]
    },
    {
      "tag": "about",
      "patterns": ["Who are you?", "What are you?", "Who you are?"],
      "responses": ["I.m Joana, your bot assistant", "I'm Joana, an Artificial Intelligent bot"]
    },
    {
      "tag": "name",
      "patterns": ["what is your name", "what should I call you", "whats your name?"],
      "responses": ["You can call me Joana.", "I'm Joana!", "Just call me as Joana"]
    },
    {
      "tag": "help",
      "patterns": [
        "Could you help me?",
        "give me a hand please",
        "Can you help?",
        "What can you do for me?",
        "I need a support",
        "I need a help",
        "support me please"
      ],
      "responses": ["Tell me how can assist you", "Tell me your problem to assist you", "Yes Sure, How can I support you"]
    },
    {
      "tag": "createaccount",
      "patterns": [
        "I need to create a new account",
        "how to open a new account",
        "I want to create an account",
        "can you create an account for me",
        "how to open a new account"
      ],
      "responses": [
        "You can just easily create a new account from our web site",
        "Just go to our web site and follow the guidelines to create a new account"
      ]
    },
    {
      "tag": "complaint",
      "patterns": ["have a complaint", "I want to raise a complaint", "there is a complaint about a service"],
      "responses": [
        "Please provide us your complaint in order to assist you",
        "Please mention your complaint, we will reach you and sorry for any inconvenience caused"
      ]
    }
  ]
}
```

With the [historical dependencies](dependencies.txt), including TensorFlow 2.7.2, run `python train.py` followed by `python chat.py` in that directory. Type `quit` to exit. Both scripts truncate and pad sequences to length 20. Training used 550 epochs and saved `chat_model`, `tokenizer.pickle` and `label_encoder.pickle`. Keep the three outputs from the same training run. Only load locally generated pickle files.

There is no confidence threshold in the demo. An unfamiliar message can still produce a confident-looking canned reply. That matters much more for answering on someone’s behalf than for a local demo. I considered the [Ubuntu Dialogue Corpus](https://www.kaggle.com/rtatman/ubuntu-dialogue-corpus) and [Cornell Movie Dialogs](https://www.cs.cornell.edu/~cristian/Cornell_Movie-Dialogs_Corpus.html), but raw dialogue would still need conversion into labeled patterns and responses for this model.
