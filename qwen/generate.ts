import { writeFileSync } from "fs";

const system = `
You are a TypeScript code generator specialized in React.
CRITICAL RULES:
1. Output ONLY valid TypeScript/TSX code
2. NO markdown code blocks (no \`\`\`)
3. NO explanations or comments outside the code
4. NO JavaScript - always use TypeScript with proper types
5. Include necessary imports
6. Use functional components with hooks
7. Export the component/hook as default
`.trim();

const inputs = [
  "Create a Button component with onClick handler",
  "Create a Counter component with increment and decrement",
  "Create a TodoList component that displays items",
  "Create a TodoItem component with checkbox",
  "Create a SearchInput component with debounce",
  "Create a Modal component with backdrop",
  "Create a Dropdown component with options",
  "Create a Tabs component with panels",
  "Create a Accordion component",
  "Create a Tooltip component",
  "Create a Badge component with variants",
  "Create a Avatar component with fallback",
  "Create a Card component with header and footer",
  "Create a Alert component with dismiss",
  "Create a Spinner component",
  "Create a ProgressBar component",
  "Create a Pagination component",
  "Create a Breadcrumb component",
  "Create a Switch toggle component",
  "Create a Slider component",
  "Create a DatePicker component",
  "Create a TimePicker component",
  "Create a ColorPicker component",
  "Create a FileUpload component",
  "Create a ImageGallery component",
  "Create a Carousel component",
  "Create a Table component with sorting",
  "Create a DataGrid component",
  "Create a Form component with validation",
  "Create a Input component with error state",
  "Create a Select component with search",
  "Create a Checkbox component",
  "Create a RadioGroup component",
  "Create a TextArea component with character count",
  "Create a RichTextEditor component",
  "Create a CodeBlock component with syntax highlighting",
  "Create a Navbar component with links",
  "Create a Sidebar component with navigation",
  "Create a Footer component",
  "Create a Header component with logo",
  "Create a Layout component with slots",
  "Create a Container component",
  "Create a Grid component",
  "Create a Stack component",
  "Create a Divider component",
  "Create a Spacer component",
  "Create a useLocalStorage hook",
  "Create a useFetch hook",
  "Create a useDebounce hook",
  "Create a useClickOutside hook",
  "Create a useMediaQuery hook",
  "Create a useIntersectionObserver hook",
  "Create a useKeyPress hook",
  "Create a useWindowSize hook",
  "Create a useScrollPosition hook",
  "Create a usePrevious hook",
  "Create a useToggle hook",
  "Create a useAsync hook",
  "Create a useInterval hook",
  "Create a useTimeout hook",
  "Create a useCopyToClipboard hook",
  "Create a useOnlineStatus hook",
  "Create a useGeolocation hook",
  "Create a useDarkMode hook",
  "Create a useHover hook",
  "Create a useFocus hook",
  "Create a Skeleton loading component",
  "Create a EmptyState component",
  "Create a ErrorBoundary component",
  "Create a Suspense wrapper component",
  "Create a LazyLoad component",
  "Create a InfiniteScroll component",
  "Create a VirtualList component",
  "Create a Draggable component",
  "Create a Resizable component",
  "Create a ContextMenu component",
  "Create a Toast notification component",
  "Create a Snackbar component",
  "Create a Dialog component",
  "Create a Drawer component",
  "Create a Popover component",
  "Create a Portal component",
  "Create a Overlay component",
  "Create a Stepper component",
  "Create a Timeline component",
  "Create a Rating component",
  "Create a Tag component",
  "Create a Chip component",
  "Create a List component",
  "Create a ListItem component",
  "Create a Menu component",
  "Create a MenuItem component",
  "Create a Toolbar component",
  "Create a IconButton component",
  "Create a FloatingActionButton component",
  "Create a ButtonGroup component",
];

const samples: { messages: { role: string; content: string }[] }[] = []; // {"messages":[{"role":"system","content":"..."},{"role":"user","content":"..."},{"role":"assistant","content":"..."}]}
for (let i = 0; i < inputs.length; i++) {
  const input = inputs[i];
  console.log(`[${i + 1}/${inputs.length}] ${input}`);

  const output = await fetch("https://api.openai.com/v1/responses", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${process.env.OPENAI_API_KEY}`,
    },
    body: JSON.stringify({
      model: "gpt-5.1-codex-mini",
      input: [
        { role: "system", content: system },
        { role: "user", content: input },
      ],
    }),
  })
    .then((r) => r.json())
    .then((data) => data.output[data.output.length - 1].content[0].text);

  if (output.includes("```")) {
    console.log(`  ⚠️  Skipped: contains markdown code blocks`);
    continue;
  }

  if (/^(Here|This|The|I |Let me|Sure|Below)/i.test(output.trim())) {
    console.log(`  ⚠️  Skipped: starts with explanation`);
    continue;
  }

  if (!output.includes(":") && !output.includes("interface") && !output.includes("type ")) {
    console.log(`  ⚠️  Skipped: missing TypeScript types`);
    continue;
  }

  if (!output.includes("import") && !output.includes("React")) {
    console.log(`  ⚠️  Skipped: missing imports`);
    continue;
  }

  samples.push({
    messages: [
      { role: "system", content: system },
      { role: "user", content: input },
      { role: "assistant", content: output },
    ],
  });

  await new Promise((resolve) => setTimeout(resolve, 500)); // just in case
}

const shuffled = samples.sort(() => Math.random() - 0.5);
const split_80_20 = Math.floor(shuffled.length * 0.8);
const train = shuffled.slice(0, split_80_20);
const valid = shuffled.slice(split_80_20);

writeFileSync("train.jsonl", train.map((s) => JSON.stringify(s)).join("\n"));
writeFileSync("valid.jsonl", valid.map((s) => JSON.stringify(s)).join("\n"));

console.log("DONE");
