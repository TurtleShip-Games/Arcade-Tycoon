-- ReplicatedStorage.Dollars | Shared display formatting, whole dollars only.
return function(value: number): string
    local digits = string.format("%.0f", math.floor(math.abs(value)))
    local grouped = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return (if value < 0 then "-$" else "$") .. grouped
end
