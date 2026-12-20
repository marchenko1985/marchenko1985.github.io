# Keras train chatbot

[Original](https://towardsdatascience.com/how-to-build-your-own-chatbot-using-deep-learning-bb41f970e281) posts describes spet by step what needs to be done to train a chat bot, and what is cools its language independend and all you need is good enough dataset.

```bash
sudo apt install python3-pip
pip install tensorflow nltk numpy scikit_learn
```

Here is combinedd train script:

[Full example `train.py`](train.py)

And demo script:

`embde:chat.py`

Bot can answer on few simple phrases from

`intents.json`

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

Unfortunatelly there is no way to use it in Slack, original idea was to answer on behalf of me to some messages

But still after short Googling it seems that there are some datasets available for such projects, like:

- [Top 15 Chatbot Datasets for NLP Projects](https://hackernoon.com/top-15-chatbot-datasets-for-nlp-projects-8k2f3zqc)
- [TOP 10 chatbot datasets assisting in ml and nlp projects](https://www.analyticsinsight.net/top-10-chatbot-datasets-assisting-in-ml-and-nlp-projects/)

And it is so cool, there is an [archive of Ubuntu support chats](https://www.kaggle.com/rtatman/ubuntu-dialogue-corpus) imagining a bot which can answer how to write a bash script :)

Or [this one](https://www.cs.cornell.edu/~cristian/Cornell_Movie-Dialogs_Corpus.html) with phrases from movies

[Original dependencies and project settings](dependencies.txt)
