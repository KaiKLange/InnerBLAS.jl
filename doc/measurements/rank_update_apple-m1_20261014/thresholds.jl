using InnerBLAS, TOML
const IB = InnerBLAS
record = TOML.parsefile(joinpath(@__DIR__,"final.toml"))
open(joinpath(@__DIR__,"threshold_choices.tsv"),"w") do io
    println(io,"type\tfile\tn\tk\tuplo\tflag\tpacked")
    for row in record["rows"]
        T = getproperty(Base,Symbol(row["type"]))
        file = Symbol(row["file"])
        algorithm = file == :default ? IB.default_algorithm(IB.syrk!,zeros(T,0,0),zeros(T,0,0)) :
                    IB.gemm_profile(T,file).bysize
        flag = row["flag"] == "N" ? IB.NoTrans() : IB.Trans()
        picked = IB.rank_k_packs(algorithm,flag,row["n"],row["k"])
        println(io,join((row["type"],row["file"],row["n"],row["k"],row["uplo"],row["flag"],picked),'\t'))
    end
end
