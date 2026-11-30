#include <iostream>
using namespace std;

template <typename T>
class Lista {
  private:
    T* ptr;
    int tam;
  public:
    Lista(int tam) {
      ptr = new T[tam];
      this->tam = tam; 
    }
    
    T ler(int index) const {
      return ptr[index];
    }

    bool adicionar(int index, T element) {
      if (index >= 0 && index < tam) {
        ptr[index] = element;
        return true;
      }
      
      return false;
    }  
};

int main(void) {
  Lista<int> l1(4);

  l1.adicionar(0, 1);
  l1.adicionar(1, 3);
  l1.adicionar(2, 5);
  l1.adicionar(3, 7);

  cout << "\nLISTA(INT): " << endl;

  for (int index = 0; index < 4; index++) {
    cout << "Elemento" << "[" << index << "]: " << l1.ler(index); 
    cout << endl;
  }

  Lista<double> l2(3);

  l2.adicionar(0, 1.3);
  l2.adicionar(1, 3.5);
  l2.adicionar(2, 5.6);

  cout << "\nLISTA(DOUBLE): " << endl;

  for (int index = 0; index < 3; index++) {
    cout << "Elemento" << "[" << index << "]: " << l2.ler(index); 
    cout << endl;
  }

  Lista<char> l3(5);

  l3.adicionar(0, 'a');
  l3.adicionar(1, 'b');
  l3.adicionar(2, 'c');
  l3.adicionar(3, 'd');
  l3.adicionar(4, 'e');

  cout << "\nLISTA(CHAR): " << endl;

  for (int index = 0; index < 5; index++) {
    cout << "Elemento" << "[" << index << "]: " << l3.ler(index); 
    cout << endl;
  }
}
