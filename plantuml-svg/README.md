# plantuml render to svg

from what i can see [gatsby-remark-plantuml](https://github.com/baerrach/gatsby-remark-plantuml/blob/master/index.js) underneath uses java to render uml diagrams

in short it works in following way

1. we gonna need jar

```bash
wget https://github.com/plantuml/plantuml/releases/download/v1.2022.12/plantuml-1.2022.12.jar
```

2. some sample uml diagram `demo.puml`

```
@startuml
kubelet -> docker : GET /info
kubelet <- docker : cpu: 4, ram: 6
kubelet -> docker : POST /containers?name=nginx
kubelet <- docker : id: 234df23
@enduml
```

3. render

```bash
cat demo.puml | java -jar plantuml-1.2022.12.jar -tsvg -pipe > demo.svg
```

will result into:

![result](demo.svg)
