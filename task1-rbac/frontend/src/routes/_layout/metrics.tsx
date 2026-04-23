import { useQuery } from "@tanstack/react-query"
import { createFileRoute, redirect } from "@tanstack/react-router"

import { UsersService } from "@/client"

async function fetchMetrics() {
  const response = await fetch("/api/v1/metrics/", {
    headers: {
      Authorization: `Bearer ${localStorage.getItem("access_token")}`,
    },
  })
  if (!response.ok) throw new Error("Failed to fetch metrics")
  return response.json() as Promise<{ users_count: number; items_count: number }>
}

export const Route = createFileRoute("/_layout/metrics")({
  component: Metrics,
  beforeLoad: async () => {
    const user = await UsersService.readUserMe()
    if (user.role !== "admin" && user.role !== "manager") {
      throw redirect({ to: "/forbidden" })
    }
  },
  head: () => ({
    meta: [{ title: "Metrics - FastAPI Template" }],
  }),
})

function Metrics() {
  const { data, isLoading, isError } = useQuery({
    queryKey: ["metrics"],
    queryFn: fetchMetrics,
  })

  return (
    <div className="flex flex-col gap-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Metrics</h1>
        <p className="text-muted-foreground">Application usage overview</p>
      </div>
      {isLoading && <p>Loading...</p>}
      {isError && <p className="text-destructive">Failed to load metrics.</p>}
      {data && (
        <div className="grid grid-cols-2 gap-4 max-w-md">
          <div className="rounded-lg border p-6 text-center">
            <p className="text-4xl font-bold">{data.users_count}</p>
            <p className="text-muted-foreground mt-1">Total Users</p>
          </div>
          <div className="rounded-lg border p-6 text-center">
            <p className="text-4xl font-bold">{data.items_count}</p>
            <p className="text-muted-foreground mt-1">Total Items</p>
          </div>
        </div>
      )}
    </div>
  )
}
