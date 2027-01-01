import { resolveErrorDialogDescription } from "@videojs/core";
import { ErrorDialog, useErrorDialogContext } from "@videojs/react";
import "./error-description.css";

// Explains the type of error, followed by the original message. By default the
// original message replaces the explanation.
export function ErrorDescription(props) {
  const { lastError } = useErrorDialogContext();
  const explanation = resolveErrorDialogDescription(
    lastError && { code: lastError.code },
  );
  // Only a string if it is not one of the explanations
  const original = resolveErrorDialogDescription(lastError);

  return (
    <ErrorDialog.Description {...props}>
      {explanation.text}
      {typeof original === "string" && (
        <code className="error-original">{original}</code>
      )}
    </ErrorDialog.Description>
  );
}
