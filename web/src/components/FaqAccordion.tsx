"use client";

import { useId, useState } from "react";
import { ChevronDown } from "lucide-react";

export interface FaqItem {
  readonly question: string;
  readonly answer: string;
}

export function FaqAccordion({ items }: { items: readonly FaqItem[] }) {
  const [openItems, setOpenItems] = useState<Record<number, boolean>>({ 0: true });
  const baseId = useId();

  const toggle = (index: number) => {
    setOpenItems((prev) => ({ ...prev, [index]: !prev[index] }));
  };

  return (
    <div className="mx-auto mt-12 grid w-full max-w-4xl gap-4">
      {items.map((item, index) => {
        const isOpen = !!openItems[index];
        return (
          <div
            key={item.question}
            className="liquid-glass-card rounded-2xl transition-colors duration-200"
          >
            <h3 className="m-0">
              <button
                type="button"
                id={`${baseId}-trigger-${index}`}
                aria-expanded={isOpen}
                aria-controls={`${baseId}-answer-${index}`}
                onClick={() => toggle(index)}
                className="flex w-full cursor-pointer items-center justify-between p-6 text-left text-base sm:text-lg font-bold text-slate-900 select-none transition-colors hover:text-slate-950"
              >
                <span>{item.question}</span>
                <span
                  className={`ml-4 flex h-7 w-7 shrink-0 items-center justify-center rounded-full transition-all duration-300 ${
                    isOpen
                      ? "rotate-180 bg-amber-50 text-[#d97706]"
                      : "bg-slate-100 text-slate-500 hover:bg-slate-200"
                  }`}
                >
                  <ChevronDown className="h-4 w-4" aria-hidden="true" />
                </span>
              </button>
            </h3>
            <section
              id={`${baseId}-answer-${index}`}
              aria-labelledby={`${baseId}-trigger-${index}`}
              inert={!isOpen}
              className="grid transition-all duration-300 ease-[cubic-bezier(0.16,1,0.3,1)]"
              style={{
                gridTemplateRows: isOpen ? "1fr" : "0fr",
                opacity: isOpen ? 1 : 0,
              }}
            >
              <div className="overflow-hidden">
                <p className="px-6 pb-6 text-sm sm:text-base leading-relaxed text-slate-600">
                  {item.answer}
                </p>
              </div>
            </section>
          </div>
        );
      })}
    </div>
  );
}
