# Problem bank tools

Rebuilds and re-checks `Algeblock/Problems/ProblemBank.bin`. Run this after changing any template.

```sh
cd Tools/ProblemBank
cp ../../Algeblock/Problems/*.swift Sources/Core/     # the app's copy is the real one
mkdir -p out && swift build -c release && .build/release/dump out
cd verify && pip install numpy
python3 check3.py 0 1     # solves every problem again from its printed text
python3 steps.py          # arithmetic in the worked steps
python3 sym.py            # derivatives and antiderivatives in the worked steps
cp ../out/ProblemBank.bin ../../../Algeblock/Problems/
```

`check3.py` reads only the question a student would see and works out the answer its own way, usually numerically, so a mistake in a template can't hide in the checker too.
