# Render a PlantUML sequence diagram to SVG from stdin

I traced the old Gatsby plugin down to the Java renderer. To reproduce the diagram independently, save this illustrative sequence as `demo.puml`.

```plantuml
@startuml
kubelet -> docker : GET /info
kubelet <- docker : cpu: 4, ram: 6
kubelet -> docker : POST /containers?name=nginx
kubelet <- docker : id: 234df23
@enduml
```

```bash
wget https://github.com/plantuml/plantuml/releases/download/v1.2022.12/plantuml-1.2022.12.jar
```

```bash
cat demo.puml | java -jar plantuml-1.2022.12.jar -tsvg -pipe > demo.svg
```

`-pipe` reads the diagram from stdin and emits the SVG on stdout. The commands retain the archive version. For new work use a supported PlantUML release. The arrows illustrate the old Docker analogy. Modern kubelets use the Container Runtime Interface.

![Illustrative info and container creation calls](demo.svg)
