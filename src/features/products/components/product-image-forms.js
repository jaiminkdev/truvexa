"use client";

import Image from "next/image";
import { useActionState } from "react";
import { ImagePlus, Trash2 } from "lucide-react";
import { removeProductImage, uploadProductImage } from "@/app/(dashboard)/products/actions";

const initialState = { status: "idle", message: "" };

function ImageActionStatus({ state }) {
  if (!state.message) return null;
  return (
    <p role={state.status === "error" ? "alert" : "status"} className={state.status === "error" ? "notice-error p-3 text-sm" : "notice-success p-3 text-sm"}>
      {state.message}
    </p>
  );
}

export function ProductImageForm({ productId, imageUrl }) {
  const [uploadState, uploadAction, uploadPending] = useActionState(uploadProductImage, initialState);
  const [removeState, removeAction, removePending] = useActionState(removeProductImage, initialState);

  return (
    <div className="space-y-4">
      {imageUrl && (
        <Image
          src={imageUrl}
          alt="Product"
          width={640}
          height={480}
          unoptimized
          className="max-h-64 w-full rounded-xl border border-[#DDEFE4] bg-[#F7FDF9] object-contain"
        />
      )}
      <form action={uploadAction} className="flex flex-col gap-3 sm:flex-row sm:items-end">
        <input type="hidden" name="product_id" value={productId} />
        <label className="block min-w-0 flex-1 text-sm font-semibold text-black">
          {imageUrl ? "Replace product image" : "Add product image"}
          <input
            className="field mt-2"
            type="file"
            name="image"
            accept="image/jpeg,image/png,image/webp"
            required
          />
          <span className="mt-1 block text-xs font-normal text-[#687B70]">JPEG, PNG, or WebP; maximum 5 MB.</span>
        </label>
        <button className="btn shrink-0" type="submit" disabled={uploadPending}>
          <ImagePlus size={16} /> {uploadPending ? "Uploading..." : "Save image"}
        </button>
      </form>
      <ImageActionStatus state={uploadState} />
      {imageUrl && (
        <form action={removeAction}>
          <input type="hidden" name="product_id" value={productId} />
          <button className="btn-secondary inline-flex items-center gap-2 text-sm" type="submit" disabled={removePending}>
            <Trash2 size={15} /> {removePending ? "Removing..." : "Remove image"}
          </button>
          <ImageActionStatus state={removeState} />
        </form>
      )}
    </div>
  );
}
