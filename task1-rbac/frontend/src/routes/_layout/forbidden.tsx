import { createFileRoute, Link } from "@tanstack/react-router"

export const Route = createFileRoute("/_layout/forbidden")({
  component: Forbidden,
  head: () => ({
    meta: [{ title: "403 Forbidden - FastAPI Template" }],
  }),
})

function Forbidden() {
  return (
    <div className="flex flex-col items-center justify-center gap-4 py-24">
      <h1 className="text-4xl font-bold">403</h1>
      <p className="text-xl text-muted-foreground">Access Denied</p>
      <p className="text-muted-foreground">
        You do not have permission to view this page.
      </p>
      <Link to="/" className="text-primary underline underline-offset-4">
        Back to Dashboard
      </Link>
    </div>
  )
}
