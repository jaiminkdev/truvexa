"use client";

import { useId, useState } from "react";
import { ChevronDown } from "lucide-react";

export function AnimatedDisclosure({
  title,
  children,
  defaultOpen = false,
  className = "",
  headerClassName = "",
  contentClassName = "",
  titleClassName = "font-semibold text-black"
}) {
  const [open, setOpen] = useState(defaultOpen);
  const contentId = useId();

  return (
    <section className={`${className} group/disclosure`}>
      <button
        type="button"
        className={`${headerClassName} flex w-full cursor-pointer list-none items-center justify-between gap-3 text-left`}
        aria-expanded={open}
        aria-controls={contentId}
        onClick={() => setOpen(current => !current)}
      >
        <span className={titleClassName}>{title}</span>
        <ChevronDown
          aria-hidden="true"
          size={18}
          strokeWidth={1.8}
          className={`shrink-0 text-[#687B70] transition-transform duration-300 ease-out motion-reduce:transition-none ${open ? "rotate-180 text-[#009B59]" : "rotate-0"}`}
        />
      </button>
      <div
        id={contentId}
        aria-hidden={!open}
        inert={!open}
        className={`grid transition-[grid-template-rows,opacity] duration-300 ease-out motion-reduce:transition-none ${
          open ? "grid-rows-[1fr] opacity-100" : "grid-rows-[0fr] opacity-0"
        }`}
      >
        <div className="min-h-0 overflow-hidden">
          <div className={contentClassName}>{children}</div>
        </div>
      </div>
    </section>
  );
}
