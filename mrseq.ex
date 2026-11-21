defmodule MRSeq do

  def map_phase(files, mapf) do

    # Combine all the files into a single string

    combined_words = Enum.map_join(files, " ", fn f ->
        {:ok, result} = File.read(f)
        IO.inspect(result, label: "Before storing to combined words")
        result
    end)

    IO.inspect(combined_words, label: "combing the files")


    # Run the string through the mapf function.

    final_output = mapf.(nil, combined_words)

    IO.inspect(final_output, label: "After map")

    final_output

    # input: ["f1", "f2"] with
    # f1: "a b"
    # f2: "a"

    # intermediate output for the word count mapper
    #[{"a", "1"}, {"b", "1"}, {"a", "2"}]

  end

  def reduce_phase(intermediate, reducef) do

    # sort the intermediate output by key. So that all values for a given key are together

    sorted_intermediate = Enum.sort(intermediate)
    IO.inspect(sorted_intermediate, label: "THE INTERMEDIATE")

    #2. Partition the sorted list into slices consisting of key/value pairs with the same key. ==============

    # split_intermediate = Enum.split_while(sorted_intermediate, &(&1.fruit == &1.fruit))

    # IO.inspect(split_intermediate, label: "THE SPLIT INTERMEDIATE")

    reduced_intermediate = Enum.reduce(sorted_intermediate, [], fn {k, v}, acc ->
      case acc do
        [] -> [{k, [v]}]
        [{last_k, last_vs} | rest] when last_k == k ->
          [{last_k, [v | last_vs]} | rest]
        _ ->
          [{k, [v]} | acc]
      end
    end)

    IO.inspect(reduced_intermediate, label: "reduced intermediates")


    final_output = Enum.map(reduced_intermediate, fn {k, v} ->
      {k, Integer.to_string(reducef.(k, v))}
    end)

    # output for the word count reducer
    #[{"a", "3"}, {"b", "1"}]
    Enum.sort(final_output)

    final_output

  end

  def run_mr_job(prog, input_dir) do
    [mapf, reducef] = load_mr(prog)
    if mapf != nil && reducef != nil do
      {_, files} = File.ls(input_dir)   # can assume files are there
      files = files |> Enum.map(fn s -> input_dir <> "/" <> s end)
      intermediate = map_phase(files, mapf)
      output = reduce_phase(intermediate, reducef)
      output = Enum.map(output, fn {k, v} -> "#{inspect({k, v})}\n" end)
      File.write("mr-out-0", output)
    else
      {:error, "Map or Reduce function is missing"}
    end
  end

  def load_mr(mr) do
    mr
    |> Code.compile_file()
    |> (fn [{mod, _} | _] -> mod end).()
    |> (fn mod -> if function_exported?(mod, :reduce, 2), do: {mod, [Function.capture(mod, :reduce, 2)]},
            else: {mod, [nil]} end).()
    |> (fn {mod, lst} -> if function_exported?(mod, :map, 2), do: [Function.capture(mod, :map, 2) | lst],
            else: [nil | lst] end).()
  end
end
