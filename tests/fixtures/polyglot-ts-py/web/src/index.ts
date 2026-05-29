// Polyglot fixture — TypeScript side. Greets a list of names in a chosen language.
import * as process from "node:process";

interface Greeting {
  name: string;
  language?: string;
}

function render(g: Greeting): string {
  const salutations: Record<string, string> = {
    en: "Hello",
    es: "Hola",
    fr: "Bonjour",
    de: "Guten Tag",
    it: "Ciao",
  };
  const sal = salutations[g.language ?? "en"] ?? "Hello";
  return `${sal}, ${g.name}!`;
}

function main(argv: string[]): number {
  if (argv.length === 0) {
    process.stderr.write("usage: index.ts <name> [<name>...]\n");
    return 64;
  }
  for (const name of argv) {
    console.log(render({ name }));
  }
  return 0;
}

process.exit(main(process.argv.slice(2)));
